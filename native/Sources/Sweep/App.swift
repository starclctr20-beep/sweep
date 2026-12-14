import AppKit
import WebKit

final class DropWebView: WKWebView {
    override init(frame: NSRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { super.init(coder: coder); registerForDraggedTypes([.fileURL]) }
    private func droppedApp(_ info: NSDraggingInfo) -> String? {
        let urls = info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        guard let u = urls.first, u.pathExtension.lowercased() == "app" else { return nil }
        return u.path
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard droppedApp(sender) != nil else { return [] }
        evaluateJavaScript("window.SweepDragState && SweepDragState(true);", completionHandler: nil)
        return .copy
    }
    override func draggingExited(_ sender: NSDraggingInfo?) {
        evaluateJavaScript("window.SweepDragState && SweepDragState(false);", completionHandler: nil)
    }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let path = droppedApp(sender) else { return false }
        evaluateJavaScript("window.SweepDragState && SweepDragState(false);", completionHandler: nil)
        evaluateJavaScript("window.SweepDrop && SweepDrop(\(jsString(path)));", completionHandler: nil)
        return true
    }
    private func jsString(_ s: String) -> String {
        let d = try? JSONEncoder().encode(s)
        return d.flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
    }
}
import Quartz

final class Bridge: NSObject, WKScriptMessageHandler {
    weak var webView: WKWebView?
    let engine = Engine.shared
    var quickLook: (([URL]) -> Void)?
    private let queue = DispatchQueue(label: "sweep.engine", qos: .userInitiated)
    private var cancel: CancelToken?
    private var lastProgress = Date.distantPast

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let id = body["id"] as? String,
              let cmd = body["cmd"] as? String else { return }
        let args = body["args"] as? [String: Any] ?? [:]

        switch cmd {
        case "bootstrap":
            reply(id, ["settings": engine.settingsDict(), "disk": engine.diskDict(),
                       "permission": engine.hasFullDiskAccess(),
                       "home": engine.home.path])
        case "scan":
            startScan(id)
        case "cancelScan":
            cancel?.cancel()
            reply(id, ["cancelled": true])
        case "clean":
            let ids = args["ids"] as? [String] ?? []
            queue.async {
                let r = self.engine.clean(ids: ids) { p in self.event("progress", p) }
                self.replyOnMain(id, r)
            }
        case "undo":
            let jid = args["journalId"] as? String ?? ""
            queue.async { let r = self.engine.undo(journalId: jid); self.replyOnMain(id, r) }
        case "history":
            queue.async { self.replyOnMain(id, ["entries": self.engine.history()]) }
        case "apps":
            queue.async {
                if self.cancel == nil { self.cancel = CancelToken() }
                let list = self.engine.appList(cancel: self.cancel!) { p in self.event("progress", p) }
                self.replyOnMain(id, ["apps": list])
            }
        case "appDetail":
            let app = args["app"] as? [String: Any] ?? [:]
            queue.async { self.replyOnMain(id, ["leftovers": self.engine.leftoverCandidates(for: app)]) }
        case "appAtPath":
            let p = args["path"] as? String ?? ""
            queue.async { self.replyOnMain(id, ["app": self.engine.appInfo(path: p) ?? [:]]) }
        case "running":
            let app = args["app"] as? [String: Any] ?? [:]
            queue.async { self.replyOnMain(id, self.engine.runningInfo(app: app)) }
        case "uninstall":
            let app = args["app"] as? [String: Any] ?? [:]
            let leftovers = args["leftovers"] as? [String] ?? []
            queue.async { self.replyOnMain(id, self.engine.uninstall(app: app, leftovers: leftovers)) }
        case "leftovers":
            queue.async {
                let token = CancelToken()
                let groups = self.engine.leftoverScan(cancel: token) { p in self.event("progress", p) }
                self.replyOnMain(id, ["groups": groups])
            }
        case "space":
            queue.async {
                let token = CancelToken()
                let r = self.engine.space(cancel: token) { p in self.event("progress", p) }
                self.replyOnMain(id, r)
            }
        case "bigFiles":
            let th = (args["threshold"] as? Int64) ?? Int64((args["threshold"] as? Int) ?? 1_073_741_824)
            queue.async {
                let token = CancelToken()
                let r = self.engine.bigFiles(threshold: th, cancel: token) { p in self.event("progress", p) }
                self.replyOnMain(id, r)
            }
        case "duplicates":
            let mode = (args["mode"] as? String) ?? "files"
            let minMB = (args["minSizeMB"] as? Int) ?? 1
            let similar = (args["similar"] as? Bool) ?? false
            queue.async {
                let token = CancelToken()
                let r = self.engine.duplicates(mode: mode, minSize: Int64(minMB) * 1024 * 1024,
                                               similar: similar, cancel: token) { p in self.event("progress", p) }
                self.replyOnMain(id, r)
            }
        case "quickLook":
            let paths = args["paths"] as? [String] ?? []
            let urls = paths.map { URL(fileURLWithPath: $0) }
            DispatchQueue.main.async { self.quickLook?(urls) }
            reply(id, ["ok": true])
        case "openFile":
            if let p = args["path"] as? String { NSWorkspace.shared.open(URL(fileURLWithPath: p)) }
            reply(id, ["ok": true])
        case "appData":
            queue.async { self.replyOnMain(id, self.engine.appData()) }
        case "fileMeta":
            let paths = args["paths"] as? [String] ?? []
            DispatchQueue.main.async { self.replyOnMain(id, self.engine.fileMeta(paths: paths)) }
        case "trashPaths":
            let paths = args["paths"] as? [String] ?? []
            queue.async { self.replyOnMain(id, self.engine.trashPaths(paths)) }
        case "pickFolder":
            DispatchQueue.main.async {
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                panel.allowsMultipleSelection = false
                panel.title = "选择要排除的目录"
                panel.prompt = "排除"
                if panel.runModal() == .OK, let u = panel.url {
                    self.reply(id, ["path": u.path])
                } else {
                    self.reply(id, ["path": ""])
                }
            }
        case "settings":
            let patch = args["patch"] as? [String: Any] ?? [:]
            queue.async { self.replyOnMain(id, ["settings": self.engine.updateSettings(patch), "disk": self.engine.diskDict()]) }
        case "reveal":
            if let p = args["path"] as? String { DispatchQueue.main.async { self.engine.reveal(path: p) } }
            reply(id, ["ok": true])
        case "openPrivacy":
            DispatchQueue.main.async { self.engine.openPrivacy() }
            reply(id, ["ok": true])
        default:
            fail(id, "unknown command")
        }
    }

    private func startScan(_ id: String) {
        cancel?.cancel()
        let token = CancelToken()
        cancel = token
        queue.async {
            let r = self.engine.scan(cancel: token) { p in self.event("progress", p) }
            self.replyOnMain(id, r)
        }
    }

    private func replyOnMain(_ id: String, _ data: [String: Any]) {
        DispatchQueue.main.async { self.reply(id, data) }
    }

    private func reply(_ id: String, _ data: [String: Any]) {
        send(["id": id, "ok": true, "data": data])
    }

    private func fail(_ id: String, _ message: String) {
        send(["id": id, "ok": false, "error": message])
    }

    private func event(_ name: String, _ data: [String: Any]) {
        let now = Date()
        if now.timeIntervalSince(lastProgress) < 0.12 { return }
        lastProgress = now
        send(["event": name, "data": data])
    }

    private func send(_ obj: [String: Any]) {
        guard let webView = webView else { return }
        let d: Data
        do { d = try JSONSerialization.data(withJSONObject: obj) } catch {
            NSLog("Sweep send JSON failed: %@", String(describing: error))
            return
        }
        guard let s = String(data: d, encoding: .utf8) else { return }
        if d.count > 900_000 { NSLog("Sweep large message %d bytes", d.count) }
        DispatchQueue.main.async {
            webView.evaluateJavaScript("window.Sweep && window.Sweep._recv(\(s));", completionHandler: nil)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate {
    var window: NSWindow!
    var webView: WKWebView!
    let bridge = Bridge()
    private var previewURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let config = WKWebViewConfiguration()
        config.userContentController.add(bridge, name: "sweep")
        config.websiteDataStore = .nonPersistent()

        webView = DropWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = self
        bridge.webView = webView

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1440, height: 900),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "Sweep"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(calibratedRed: 0.94, green: 0.93, blue: 0.97, alpha: 1)
        window.minSize = NSSize(width: 1180, height: 760)
        window.contentView = webView
        window.center()
        window.makeKeyAndOrderFront(nil)

        buildMenu()

        if let res = Bundle.main.resourceURL {
            let index = res.appendingPathComponent("ui/index.html")
            webView.loadFileURL(index, allowingReadAccessTo: res)
        }

        bridge.quickLook = { [weak self] urls in self?.showQuickLook(urls) }
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showQuickLook(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        previewURLs = urls
        guard let panel = QLPreviewPanel.shared() else { return }
        panel.dataSource = self
        panel.delegate = self
        panel.currentPreviewItemIndex = 0
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { true }

    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = self
        panel.delegate = self
    }

    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {}

    private func buildMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 Sweep", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 Sweep", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出 Sweep", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "显示")
        let reload = NSMenuItem(title: "重新载入界面", action: #selector(reloadUI), keyEquivalent: "r")
        reload.target = self
        viewMenu.addItem(reload)
        viewItem.submenu = viewMenu
        main.addItem(viewItem)

        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "窗口")
        winMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        winItem.submenu = winMenu
        main.addItem(winItem)

        NSApp.mainMenu = main
    }

    @objc private func reloadUI() { webView.reload() }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let shot = ProcessInfo.processInfo.environment["SWEEP_SHOT"] else { return }
        let route = ProcessInfo.processInfo.environment["SWEEP_ROUTE"] ?? ""
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            if !route.isEmpty {
                webView.evaluateJavaScript("var el=document.querySelector('[data-route=\"\(route)\"]'); if(el){el.click()} else if(window.SweepGo){window.SweepGo('\(route)')}; 'ok'", completionHandler: nil)
            }
            if let js = ProcessInfo.processInfo.environment["SWEEP_JS"] {
                webView.evaluateJavaScript(js, completionHandler: nil)
            }
        }
        let delay = Double(ProcessInfo.processInfo.environment["SWEEP_SHOT_DELAY"] ?? "") ?? 2.2
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            webView.evaluateJavaScript("window.getSelection().removeAllRanges(); if (document.activeElement) document.activeElement.blur(); 'ok'") { _, _ in
                let cfg = WKSnapshotConfiguration()
                cfg.rect = webView.bounds
                webView.takeSnapshot(with: cfg) { image, error in
                    if let image = image,
                       let tiff = image.tiffRepresentation,
                       let rep = NSBitmapImageRep(data: tiff),
                       let png = rep.representation(using: .png, properties: [:]) {
                        try? png.write(to: URL(fileURLWithPath: shot))
                        print("shot:", shot, image.size)
                    } else {
                        print("shot failed:", error?.localizedDescription ?? "?")
                    }
                    NSApp.terminate(nil)
                }
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        print("nav failed:", error.localizedDescription)
    }
}


extension AppDelegate: QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { previewURLs.count }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        guard index >= 0 && index < previewURLs.count else { return nil }
        return previewURLs[index] as NSURL
    }
}
