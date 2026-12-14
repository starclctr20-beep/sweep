import Foundation
import AppKit
import CryptoKit
import ImageIO
import CoreGraphics

struct Settings: Codable {
    var autoScan = true
    var confirm = true
    var undoDays = 30
    var excluded: [String] = []
    var threshold: Int64 = 1_073_741_824
    var scanTier = "enhanced"
    var protectedPaths: [String] = []
    var protectedBundles: [String] = []
    var spotlightEvidence = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        autoScan = try c.decodeIfPresent(Bool.self, forKey: .autoScan) ?? true
        confirm = try c.decodeIfPresent(Bool.self, forKey: .confirm) ?? true
        undoDays = try c.decodeIfPresent(Int.self, forKey: .undoDays) ?? 30
        excluded = try c.decodeIfPresent([String].self, forKey: .excluded) ?? []
        threshold = try c.decodeIfPresent(Int64.self, forKey: .threshold) ?? 1_073_741_824
        scanTier = try c.decodeIfPresent(String.self, forKey: .scanTier) ?? "enhanced"
        protectedPaths = try c.decodeIfPresent([String].self, forKey: .protectedPaths) ?? []
        protectedBundles = try c.decodeIfPresent([String].self, forKey: .protectedBundles) ?? []
        spotlightEvidence = try c.decodeIfPresent(Bool.self, forKey: .spotlightEvidence) ?? true
    }
}

struct JournalItem: Codable {
    var original: String
    var trashed: String?
    var bytes: Int64
}

struct JournalEntry: Codable {
    var id: String
    var date: Date
    var kind: String
    var label: String
    var items: [JournalItem]
    var permanent: Bool
    var undone: Bool
}

final class CancelToken {
    private let lock = NSLock()
    private var flag = false
    var cancelled: Bool { lock.lock(); defer { lock.unlock() }; return flag }
    func cancel() { lock.lock(); flag = true; lock.unlock() }
}

struct AppInfo {
    var path: String
    var name: String
    var bundleID: String
    var version: String
    var bytes: Int64
    var lastUsed: Date?
}

struct CategorySpec {
    var id: String
    var title: String
    var subtitle: String
    var risk: String
    var kind: String
    var roots: [String]
    var ext: [String] = []
    var minAgeDays: Int = 0
    var permanent: Bool = false
}

final class Engine {
    static let shared = Engine()

    let fm = FileManager.default
    let home = FileManager.default.homeDirectoryForCurrentUser
    private(set) var settings: Settings
    private(set) var journal: [JournalEntry]

    private let support: URL
    private var lsNameCache: [String: String] = [:]
    private var lsIndexing = false
    private let configURL: URL
    private let journalURL: URL

    init() {
        support = home.appendingPathComponent("Library/Application Support/Sweep", isDirectory: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        configURL = support.appendingPathComponent("config.json")
        journalURL = support.appendingPathComponent("journal.json")
        if let d = try? Data(contentsOf: configURL),
           let s = try? JSONDecoder().decode(Settings.self, from: d) {
            settings = s
        } else {
            settings = Settings()
        }
        if let d = try? Data(contentsOf: journalURL),
           let j = try? JSONDecoder().decode([JournalEntry].self, from: d) {
            journal = j
        } else {
            journal = []
        }
    }

    // MARK: - persistence

    private func saveConfig() {
        do {
            let d = try JSONSerialization.data(withJSONObject: settingsDict(), options: [])
            try d.write(to: configURL)
        } catch { NSLog("sweep config save failed: %@", String(describing: error)) }
    }

    private func saveJournal() {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        if let d = try? enc.encode(journal) { try? d.write(to: journalURL) }
    }

    func updateSettings(_ patch: [String: Any]) -> [String: Any] {
        if let v = patch["autoScan"] as? Bool { settings.autoScan = v }
        if let v = patch["confirm"] as? Bool { settings.confirm = v }
        if let v = patch["undoDays"] as? Int { settings.undoDays = max(1, min(90, v)) }
        if let v = patch["threshold"] as? Int64 { settings.threshold = v }
        if let v = patch["threshold"] as? Int { settings.threshold = Int64(v) }
        if let v = patch["scanTier"] as? String, ["strict", "enhanced", "deep"].contains(v) { settings.scanTier = v }
        if let v = patch["addExcluded"] as? String, !v.isEmpty, !settings.excluded.contains(v) {
            settings.excluded.append(v)
        }
        if let v = patch["removeExcluded"] as? String {
            settings.excluded.removeAll { $0 == v }
        }
        if let v = patch["addProtectedPath"] as? String, !v.isEmpty, !settings.protectedPaths.contains(v) {
            settings.protectedPaths.append(v)
        }
        if let v = patch["removeProtectedPath"] as? String {
            settings.protectedPaths.removeAll { $0 == v }
        }
        if let v = patch["addProtectedBundle"] as? String, !v.isEmpty, !settings.protectedBundles.contains(v) {
            settings.protectedBundles.append(v)
        }
        if let v = patch["removeProtectedBundle"] as? String {
            settings.protectedBundles.removeAll { $0 == v }
        }
        if let v = patch["spotlightEvidence"] as? Bool { settings.spotlightEvidence = v }
        saveConfig()
        return settingsDict()
    }

    func settingsDict() -> [String: Any] {
        return ["autoScan": settings.autoScan, "confirm": settings.confirm,
                "undoDays": settings.undoDays, "excluded": settings.excluded,
                "threshold": settings.threshold, "scanTier": settings.scanTier,
                "protectedPaths": settings.protectedPaths, "protectedBundles": settings.protectedBundles,
                "spotlightEvidence": settings.spotlightEvidence, "version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"]
    }

    // MARK: - disk / permission

    func diskDict() -> [String: Any] {
        let root = URL(fileURLWithPath: "/")
        var total: Int64 = 0
        var free: Int64 = 0
        if let v = try? root.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]) {
            total = Int64(v.volumeTotalCapacity ?? 0)
            free = v.volumeAvailableCapacityForImportantUsage ?? 0
        }
        if total == 0, let v = try? root.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]) {
            total = Int64(v.volumeTotalCapacity ?? 0)
            free = Int64(v.volumeAvailableCapacity ?? 0)
        }
        return ["total": total, "free": free, "used": max(0, total - free)]
    }

    func hasFullDiskAccess() -> Bool {
        let probes = ["Library/Messages/chat.db",
                      "Library/Safari/History.db",
                      "Library/Application Support/MobileSync",
                      "Library/Mail"]
        var saw = false
        for rel in probes {
            let p = home.appendingPathComponent(rel).path
            guard fm.fileExists(atPath: p) else { continue }
            saw = true
            if fm.isReadableFile(atPath: p) { return true }
        }
        return !saw
    }


    // MARK: - protection

    private func expandPath(_ p: String) -> String {
        (p as NSString).expandingTildeInPath
    }

    func isProtectedPath(_ p: String) -> Bool {
        let target = expandPath(p)
        for raw in settings.protectedPaths {
            let base = expandPath(raw).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if base.isEmpty { continue }
            let prefix = "/" + base
            if target == prefix || target.hasPrefix(prefix + "/") { return true }
        }
        return false
    }

    func isProtectedBundle(_ bid: String) -> Bool {
        let b = bid.lowercased()
        return settings.protectedBundles.contains { $0.lowercased() == b }
    }

    func pathHitsProtectedBundle(_ path: String) -> Bool {
        let lower = path.lowercased()
        return settings.protectedBundles.contains { !$0.isEmpty && lower.contains($0.lowercased()) }
    }

    // MARK: update check

    func checkUpdate() -> [String: Any] {
        let current = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0"
        guard let url = URL(string: "https://api.github.com/repos/starclctr20-beep/sweep/releases/latest") else {
            return ["ok": false, "error": "bad url"]
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        req.setValue("Sweep/" + current, forHTTPHeaderField: "User-Agent")

        let sem = DispatchSemaphore(value: 0)
        var out: [String: Any] = ["ok": false, "error": "网络不可用"]

        URLSession.shared.dataTask(with: req) { data, _, err in
            defer { sem.signal() }
            if let err = err { out = ["ok": false, "error": err.localizedDescription]; return }
            guard let data = data,
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = obj["tag_name"] as? String else {
                out = ["ok": false, "error": "无法解析版本信息"]
                return
            }
            let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            func parts(_ v: String) -> [Int] {
                v.split(separator: ".").map { Int($0.prefix(while: { $0.isNumber })) ?? 0 }
            }
            let a = parts(latest), b = parts(current)
            var newer = false
            for i in 0..<max(a.count, b.count) {
                let x = i < a.count ? a[i] : 0
                let y = i < b.count ? b[i] : 0
                if x != y { newer = x > y; break }
            }
            out = [
                "ok": true,
                "current": current,
                "latest": latest,
                "newer": newer,
                "url": (obj["html_url"] as? String) ?? "https://github.com/starclctr20-beep/sweep/releases"
            ]
        }.resume()

        if sem.wait(timeout: .now() + 10) == .timedOut {
            return ["ok": false, "error": "检查超时"]
        }
        return out
    }

    func openURLString(_ raw: String) {
        guard let url = URL(string: raw), let scheme = url.scheme?.lowercased(),
              scheme == "https",
              url.host == "github.com",
              url.path.hasPrefix("/starclctr20-beep/sweep") else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: - helpers

    func sizeKB(_ path: String) -> Int64 {
        guard fm.fileExists(atPath: path) else { return 0 }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/du")
        p.arguments = ["-sk", path]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = Pipe()
        do { try p.run() } catch { return 0 }
        p.waitUntilExit()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        guard let s = String(data: data, encoding: .utf8),
              let first = s.split(separator: "\t").first,
              let kb = Int64(first) else { return 0 }
        return kb * 1024
    }

    func countFiles(_ path: String) -> Int {
        guard fm.fileExists(atPath: path) else { return 0 }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/find")
        p.arguments = [path, "-type", "f"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = Pipe()
        do { try p.run() } catch { return 0 }
        var count = 0
        let h = out.fileHandleForReading
        while true {
            let d = h.availableData
            if d.isEmpty { break }
            for b in d where b == 10 { count += 1 }
        }
        p.waitUntilExit()
        return count
    }

    func children(_ path: String) -> [URL] {
        guard let all = try? fm.contentsOfDirectory(at: URL(fileURLWithPath: path),
                                                   includingPropertiesForKeys: [.isDirectoryKey],
                                                   options: []) else { return [] }
        return all.filter { !isExcluded($0.path) }
    }

    func isExcluded(_ path: String) -> Bool {
        let p = (path as NSString).standardizingPath
        for ex in settings.excluded {
            let e = (ex as NSString).standardizingPath
            if p == e || p.hasPrefix(e + "/") { return true }
        }
        return false
    }

    private func allowedTarget(_ path: String) -> Bool {
        let p = (path as NSString).standardizingPath
        let h = home.path
        if p == h || p == "/" || p.count < 3 { return false }
        let ok = [h + "/", "/Applications/"]
        return ok.contains { p.hasPrefix($0) }
    }

    private func normalize(_ s: String) -> String {
        return s.lowercased().replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".app", with: "")
            .replacingOccurrences(of: "-", with: "")
    }

    // MARK: - categories

    private func browserCacheRoots() -> [String] {
        let caches = home.appendingPathComponent("Library/Caches").path
        return ["com.apple.Safari", "Google", "com.microsoft.edgemac", "Firefox",
                "com.brave.Browser", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
                "company.thebrowser.Browser", "com.kagi.kagimacOS"].map { caches + "/" + $0 }
    }

    private func developerCacheRoots() -> [String] {
        let lib = home.appendingPathComponent("Library").path
        return [lib + "/Developer/Xcode/DerivedData", lib + "/Caches/Homebrew",
                lib + "/Caches/Yarn", lib + "/Caches/pnpm", lib + "/Caches/CocoaPods",
                lib + "/Caches/pip", home.path + "/.npm/_cacache",
                home.path + "/.cache/pip", home.path + "/.pnpm-store",
                home.path + "/.gradle/caches", home.path + "/.composer/cache"]
    }

    func specs() -> [CategorySpec] {
        let lib = home.appendingPathComponent("Library").path
        let caches = lib + "/Caches"
        var list: [CategorySpec] = []
        list.append(CategorySpec(id: "cache", title: "系统缓存", subtitle: "~/Library/Caches · 可重建；浏览器与开发缓存单列",
                                 risk: "safe", kind: "children", roots: [caches]))
        list.append(CategorySpec(id: "dev", title: "开发者缓存", subtitle: "Xcode · Homebrew · npm · Yarn · pnpm · CocoaPods",
                                 risk: "safe", kind: "children", roots: developerCacheRoots()))
        list.append(CategorySpec(id: "browser", title: "浏览器缓存", subtitle: "Safari / Chrome / Edge / Firefox 等 · 不含登录状态",
                                 risk: "safe", kind: "children", roots: browserCacheRoots()))
        list.append(CategorySpec(id: "appcache", title: "应用缓存", subtitle: "各 App 容器与共享容器内的 Caches · 可重建",
                                 risk: "safe", kind: "appcaches", roots: [lib + "/Containers", lib + "/Group Containers"]))
        list.append(CategorySpec(id: "applogs", title: "应用日志", subtitle: "各 App 容器与共享容器内的 Logs · 不含文档",
                                 risk: "safe", kind: "applogs", roots: [lib + "/Containers", lib + "/Group Containers"]))
        list.append(CategorySpec(id: "logs", title: "日志与报告", subtitle: "~/Library/Logs · 仅 7 天前的日志和崩溃报告",
                                 risk: "safe", kind: "logs", roots: [lib + "/Logs"], minAgeDays: 7))
        list.append(CategorySpec(id: "sim", title: "模拟器缓存", subtitle: "CoreSimulator/Caches · 不含模拟器用户数据",
                                 risk: "safe", kind: "children", roots: [lib + "/Developer/CoreSimulator/Caches"]))
        list.append(CategorySpec(id: "mail", title: "邮件附件缓存", subtitle: "Mail Downloads · 可从邮件重新下载",
                                 risk: "safe", kind: "attachments", roots: [lib + "/Mail"]))
        list.append(CategorySpec(id: "installer", title: "旧安装包", subtitle: "~/Downloads 中 90 天前的 .dmg / .pkg / .iso · 需确认",
                                 risk: "caution", kind: "files", roots: [home.path + "/Downloads"],
                                 ext: ["dmg", "pkg", "iso"], minAgeDays: 90))
        list.append(CategorySpec(id: "iosupdates", title: "iOS 更新文件", subtitle: "30 天前的 .ipsw 固件包 · 需确认",
                                 risk: "caution", kind: "files", roots: [lib + "/iTunes/iPhone Software Updates",
                                                                          lib + "/iTunes/iPad Software Updates"],
                                 ext: ["ipsw"], minAgeDays: 30))
        list.append(CategorySpec(id: "archives", title: "Xcode 归档", subtitle: "Xcode/Archives · 含构建产物，需逐项确认",
                                 risk: "caution", kind: "children", roots: [lib + "/Developer/Xcode/Archives"]))
        list.append(CategorySpec(id: "simdata", title: "模拟器数据", subtitle: "CoreSimulator/Devices · 含虚拟设备数据，需确认",
                                 risk: "caution", kind: "children", roots: [lib + "/Developer/CoreSimulator/Devices"]))
        list.append(CategorySpec(id: "iosbackup", title: "iOS 设备备份", subtitle: "MobileSync/Backup · 含设备备份，需确认",
                                 risk: "caution", kind: "children", roots: [lib + "/Application Support/MobileSync/Backup"]))
        list.append(CategorySpec(id: "trash", title: "废纸篓", subtitle: "清空后不可恢复 · 需确认",
                                 risk: "caution", kind: "children", roots: [home.path + "/.Trash"], permanent: true))
        return list
    }

    private func attachmentsDirs(under root: String) -> [URL] {
        var dirs: [URL] = []
        let keys: [URLResourceKey] = [.isDirectoryKey]
        guard let e = fm.enumerator(at: URL(fileURLWithPath: root), includingPropertiesForKeys: keys,
                                    options: [.skipsHiddenFiles], errorHandler: { _, _ in true }) else { return dirs }
        var n = 0
        for case let u as URL in e {
            n += 1
            if n > 200_000 { break }
            if u.lastPathComponent == "Attachments", (try? u.resourceValues(forKeys: Set(keys)))?.isDirectory == true {
                dirs.append(u)
            }
        }
        return dirs
    }

    private func fileTargets(_ spec: CategorySpec) -> [URL] {
        var out: [URL] = []
        let cutoff = Date().addingTimeInterval(-Double(spec.minAgeDays) * 86_400)
        for root in spec.roots {
            guard let all = try? fm.contentsOfDirectory(at: URL(fileURLWithPath: root),
                                                       includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey],
                                                       options: [.skipsHiddenFiles]) else { continue }
            for u in all {
                if isExcluded(u.path) { continue }
                guard spec.ext.contains(u.pathExtension.lowercased()) else { continue }
                let v = try? u.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
                if let m = v?.contentModificationDate, m > cutoff { continue }
                out.append(u)
            }
        }
        return out
    }

    private func logTargets(_ spec: CategorySpec) -> [URL] {
        var out: [URL] = []
        let cutoff = Date().addingTimeInterval(-Double(spec.minAgeDays) * 86_400)
        for root in spec.roots {
            guard let e = fm.enumerator(at: URL(fileURLWithPath: root),
                                        includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
                                        options: [.skipsHiddenFiles], errorHandler: { _, _ in true }) else { continue }
            for case let u as URL in e {
                if isExcluded(u.path) { continue }
                guard let v = try? u.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey]),
                      v.isRegularFile == true else { continue }
                if let m = v.contentModificationDate, m < cutoff { out.append(u) }
                if out.count > 5000 { return out }
            }
        }
        return out
    }

    private func mailTargets(_ spec: CategorySpec) -> [URL] {
        var out: [URL] = []
        for root in spec.roots {
            for dir in attachmentsDirs(under: root) {
                if isExcluded(dir.path) { continue }
                if let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                    out.append(contentsOf: items)
                }
                if out.count > 5000 { return out }
            }
        }
        return out
    }

    private func appContainerTargets(_ spec: CategorySpec, leaf: String) -> [URL] {
        var out: [URL] = []
        for root in spec.roots {
            guard let names = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for n in names {
                let container = root + "/" + n
                if isExcluded(container) { continue }
                let candidate = root.contains("Group Containers")
                    ? container + "/Library/" + leaf
                    : container + "/Data/Library/" + leaf
                if fm.fileExists(atPath: candidate) && !isExcluded(candidate) {
                    out.append(URL(fileURLWithPath: candidate))
                }
            }
        }
        return out
    }

    private func allTargets(for spec: CategorySpec) -> [URL] {
        switch spec.kind {
        case "files": return fileTargets(spec)
        case "logs": return logTargets(spec)
        case "attachments": return mailTargets(spec)
        case "appcaches": return appContainerTargets(spec, leaf: "Caches")
        case "applogs": return appContainerTargets(spec, leaf: "Logs")
        default:
            var out: [URL] = []
            for root in spec.roots { out.append(contentsOf: children(root)) }
            if spec.id == "cache" {
                let reserved = Set(browserCacheRoots() + developerCacheRoots().filter { $0.hasPrefix(home.path + "/Library/Caches/") })
                out.removeAll { u in
                    reserved.contains { r in u.path == r || r.hasPrefix(u.path + "/") }
                }
            }
            return out
        }
    }

    private func targets(for spec: CategorySpec) -> [URL] {
        allTargets(for: spec).filter { !isProtectedPath($0.path) && !pathHitsProtectedBundle($0.path) }
    }

    private func measure(_ spec: CategorySpec, cancel: CancelToken, progress: (String, Int64) -> Void) -> (Int64, Int) {
        if cancel.cancelled { return (0, 0) }
        progress(spec.roots.first ?? spec.title, 0)
        let targets = targets(for: spec)
        guard !targets.isEmpty else { return (0, 0) }
        if ["appcaches", "applogs", "children"].contains(spec.kind) {
            let sizes = duSizes(targets.map { $0.path })
            return (sizes.values.reduce(0, +), targets.count)
        }
        var bytes: Int64 = 0
        for u in targets {
            if cancel.cancelled { break }
            bytes += (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map(Int64.init) ?? 0
        }
        return (bytes, targets.count)
    }

    // MARK: - scan

    func scan(cancel: CancelToken, progress: ([String: Any]) -> Void) -> [String: Any] {
        let started = Date()
        var cats: [[String: Any]] = []
        var total: Int64 = 0
        var safe: Int64 = 0
        var caution: Int64 = 0
        var files = 0
        let list = specs()
        for (i, spec) in list.enumerated() {
            if cancel.cancelled { break }
            let (bytes, n) = measure(spec, cancel: cancel) { path, bytes in
                progress(["phase": spec.title, "path": path, "bytes": bytes, "index": i, "count": list.count])
            }
            if bytes == 0 && n == 0 { continue }
            total += bytes
            if spec.risk == "safe" { safe += bytes } else { caution += bytes }
            files += n
            cats.append(["id": spec.id, "title": spec.title, "subtitle": spec.subtitle,
                         "risk": spec.risk, "bytes": bytes, "files": n,
                         "permanent": spec.permanent])
        }
        cats.sort { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
        return ["categories": cats, "totalBytes": total, "safeBytes": safe, "cautionBytes": caution,
                "files": files, "elapsed": Date().timeIntervalSince(started),
                "permission": hasFullDiskAccess(), "disk": diskDict()]
    }

    // MARK: - clean

    func clean(ids: [String], progress: ([String: Any]) -> Void) -> [String: Any] {
        let selected = specs().filter { ids.contains($0.id) }
        var items: [JournalItem] = []
        var freed: Int64 = 0
        var permanent = false
        var errors: [String] = []
        for spec in selected {
            if spec.permanent { permanent = true }
            let list = targets(for: spec)
            for (i, u) in list.enumerated() {
                let p = u.path
                guard allowedTarget(p) else { errors.append(p); continue }
                let b = sizeKB(p)
                progress(["phase": spec.title, "path": p, "index": i, "count": list.count])
                do {
                    if spec.permanent {
                        try fm.removeItem(at: u)
                        items.append(JournalItem(original: p, trashed: nil, bytes: b))
                    } else {
                        var r: NSURL?
                        try fm.trashItem(at: u, resultingItemURL: &r)
                        items.append(JournalItem(original: p, trashed: r?.path, bytes: b))
                    }
                    freed += b
                } catch {
                    errors.append(p)
                }
            }
        }
        let entry = JournalEntry(id: UUID().uuidString, date: Date(), kind: "clean",
                                 label: selected.map { $0.title }.joined(separator: " · "),
                                 items: items, permanent: permanent, undone: false)
        journal.insert(entry, at: 0)
        saveJournal()
        return ["freed": freed, "count": items.count, "journalId": entry.id,
                "permanent": permanent, "errors": errors]
    }

    func trashPaths(_ paths: [String]) -> [String: Any] {
        var items: [JournalItem] = []
        var freed: Int64 = 0
        var errors: [String] = []
        for p in paths {
            if isProtectedPath(p) || pathHitsProtectedBundle(p) {
                errors.append("受保护：\(p)")
                continue
            }
            guard allowedTarget(p) else { errors.append(p); continue }
            guard !isExcluded(p), fm.fileExists(atPath: p) else { errors.append(p); continue }
            let b = sizeKB(p)
            let res = moveToTrash(p)
            if let dest = res.0 {
                items.append(JournalItem(original: p, trashed: dest, bytes: b))
                freed += b
            } else {
                errors.append("\(p)：\(res.1 ?? "未知错误")")
            }
        }
        if !items.isEmpty {
            let entry = JournalEntry(id: UUID().uuidString, date: Date(), kind: "trash",
                                     label: "手动移入废纸篓", items: items, permanent: false, undone: false)
            journal.insert(entry, at: 0)
            saveJournal()
            return ["freed": freed, "count": items.count, "journalId": entry.id, "permanent": false, "errors": errors]
        }
        return ["freed": freed, "count": 0, "permanent": false, "errors": errors]
    }

    func undo(journalId: String) -> [String: Any] {
        guard let idx = journal.firstIndex(where: { $0.id == journalId }) else {
            return ["error": "找不到这次记录"]
        }
        if journal[idx].permanent { return ["error": "包含永久删除的项目，无法撤销"] }
        var restored = 0
        for item in journal[idx].items {
            guard let t = item.trashed else { continue }
            if fm.fileExists(atPath: t) && !fm.fileExists(atPath: item.original) {
                let parent = (item.original as NSString).deletingLastPathComponent
                try? fm.createDirectory(atPath: parent, withIntermediateDirectories: true)
                if (try? fm.moveItem(atPath: t, toPath: item.original)) != nil { restored += 1 }
            }
        }
        journal[idx].undone = true
        saveJournal()
        return ["restored": restored, "count": journal[idx].items.count]
    }

    func history() -> [[String: Any]] {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"
        return journal.prefix(30).map { e in
            ["id": e.id, "date": f.string(from: e.date), "kind": e.kind, "label": e.label,
             "count": e.items.count, "permanent": e.permanent,
             "bytes": e.items.reduce(0) { $0 + $1.bytes }, "undone": e.undone]
        }
    }

    // MARK: - duplicates

    private func duplicateRoots(_ mode: String) -> [URL] {
        let names = mode == "photos"
            ? ["Pictures", "Downloads", "Desktop", "Documents", "Movies"]
            : ["Downloads", "Documents", "Desktop", "Pictures", "Movies", "Music"]
        return names.map { home.appendingPathComponent($0) }
    }

    private func isPhotoPath(_ u: URL) -> Bool {
        ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp"].contains(u.pathExtension.lowercased())
    }

    private func enumeratedFiles(_ roots: [URL], minSize: Int64, photosOnly: Bool) -> [URL] {
        var out: [URL] = []
        let keys: [URLResourceKey] = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        for root in roots {
            guard let en = fm.enumerator(at: root, includingPropertiesForKeys: keys,
                                         options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let u as URL in en {
                if u.path.contains(".photoslibrary") { continue }
                guard let v = try? u.resourceValues(forKeys: Set(keys)) else { continue }
                if v.isSymbolicLink == true || v.isRegularFile != true { continue }
                let size = Int64(v.fileSize ?? 0)
                if size < minSize { continue }
                if photosOnly && !isPhotoPath(u) { continue }
                out.append(u)
                if out.count >= 40_000 { return out }
            }
        }
        return out
    }

    private func sha256Prefix(_ url: URL, bytes: Int) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        let d = (try? h.read(upToCount: bytes)) ?? Data()
        guard !d.isEmpty else { return nil }
        return SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
    }

    private func sha256Full(_ url: URL) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        var hasher = SHA256()
        while true {
            guard let d = try? h.read(upToCount: 1 << 20), !d.isEmpty else { break }
            hasher.update(data: d)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    func duplicates(mode: String, minSize: Int64, similar: Bool, cancel: CancelToken, progress: ([String: Any]) -> Void) -> [String: Any] {
        let t0 = Date()
        if mode == "photos" { return photoDuplicates(minSize: minSize, similar: similar, cancel: cancel, progress: progress, started: t0) }
        return fileDuplicates(minSize: minSize, cancel: cancel, progress: progress, started: t0)
    }

    private func fileDuplicates(minSize: Int64, cancel: CancelToken, progress: ([String: Any]) -> Void, started: Date) -> [String: Any] {
        let files = enumeratedFiles(duplicateRoots("files"), minSize: minSize, photosOnly: false)
        progress(["phase": "重复文件", "path": "按大小分组", "index": 0, "count": files.count])
        var bySize: [Int64: [URL]] = [:]
        for u in files {
            let key = (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map(Int64.init) ?? 0
            if key > 0 { bySize[key, default: []].append(u) }
        }
        var candidates: [(Int64, [URL])] = bySize.compactMap { k, v in v.count > 1 ? (k, v) : nil }
        candidates.sort { $0.0 > $1.0 }
        var stage: [String: [URL]] = [:]
        for (size, list) in candidates {
            if cancel.cancelled { break }
            for u in list {
                if let p = sha256Prefix(u, bytes: 16 * 1024) {
                    stage["\(size):\(p)", default: []].append(u)
                }
            }
        }
        var groups: [[String: Any]] = []
        var scanned = 0
        for (_, list) in stage where list.count > 1 {
            if cancel.cancelled { break }
            var byHash: [String: [URL]] = [:]
            for u in list {
                if cancel.cancelled { break }
                if let h = sha256Full(u) { byHash[h, default: []].append(u) }
            }
            for (h, urls) in byHash where urls.count > 1 {
                scanned += urls.count
                let size = (try? urls[0].resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map(Int64.init) ?? 0
                let sorted = urls.sorted { a, b in
                    let ma = (try? a.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                    let mb = (try? b.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                    return ma < mb
                }
                var items: [[String: Any]] = []
                for (i, u) in sorted.enumerated() {
                    let m = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                    items.append(["name": u.lastPathComponent, "path": u.path, "bytes": size,
                                  "mtime": m.map { Int($0.timeIntervalSince1970) } ?? 0,
                                  "keep": i == 0])
                }
                groups.append(["id": h, "kind": "files", "count": urls.count,
                               "total": size * Int64(urls.count), "bytes": size * Int64(urls.count - 1),
                               "items": items])
            }
        }
        groups.sort { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
        if groups.count > 300 { groups = Array(groups.prefix(300)) }
        let recover = groups.reduce(Int64(0)) { $0 + ($1["bytes"] as? Int64 ?? 0) }
        return ["groups": groups, "files": scanned, "totalBytes": recover,
                "elapsed": Date().timeIntervalSince(started), "mode": "files"]
    }

    private func dHashAndAHash(_ url: URL) -> (UInt64, UInt64, Int, Int)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 128,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCache: false
              ] as CFDictionary) else { return nil }
        let w = 9, h = 8
        var gray = [UInt8](repeating: 0, count: w * h)
        let cs = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(data: &gray, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: w, space: cs, bitmapInfo: 0) else { return nil }
        ctx.interpolationQuality = .low
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var d: UInt64 = 0
        var idx = 0
        for y in 0..<8 {
            for x in 0..<8 {
                if gray[y * w + x] < gray[y * w + x + 1] { d |= (1 << UInt64(idx)) }
                idx += 1
            }
        }
        var sum: UInt64 = 0
        for y in 0..<8 { for x in 0..<8 { sum += UInt64(gray[y * w + x]) } }
        let avg = UInt8(clamping: Int(sum / 64))
        var a: UInt64 = 0
        idx = 0
        for y in 0..<8 { for x in 0..<8 { if gray[y * w + x] >= avg { a |= (1 << UInt64(idx)) }; idx += 1 } }
        return (d, a, cg.width, cg.height)
    }

    private func photoDuplicates(minSize: Int64, similar: Bool, cancel: CancelToken, progress: ([String: Any]) -> Void, started: Date) -> [String: Any] {
        if !similar {
            let files = enumeratedFiles(duplicateRoots("photos"), minSize: max(minSize, 64 * 1024), photosOnly: true)
            var bySize: [Int64: [URL]] = [:]
            for u in files {
                let size = (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map(Int64.init) ?? 0
                if size > 0 { bySize[size, default: []].append(u) }
            }
            var stage: [String: [URL]] = [:]
            for (size, list) in bySize where list.count > 1 {
                for u in list { if let p = sha256Prefix(u, bytes: 16 * 1024) { stage["\(size):\(p)", default: []].append(u) } }
            }
            var groups: [[String: Any]] = []
            for (_, list) in stage where list.count > 1 {
                var byHash: [String: [URL]] = [:]
                for u in list { if let h = sha256Full(u) { byHash[h, default: []].append(u) } }
                for (h, urls) in byHash where urls.count > 1 {
                    let size = (try? urls[0].resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map(Int64.init) ?? 0
                    var items: [[String: Any]] = []
                    for (i, u) in urls.enumerated() {
                        var it: [String: Any] = ["name": u.lastPathComponent, "path": u.path, "bytes": size, "keep": i == 0]
                        if i < 6 { it["thumb"] = photoThumb(u) }
                        items.append(it)
                    }
                    groups.append(["id": h, "kind": "photos", "count": urls.count, "total": size * Int64(urls.count),
                                   "bytes": size * Int64(urls.count - 1), "items": items])
                }
            }
            groups.sort { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
            let recover = groups.reduce(Int64(0)) { $0 + ($1["bytes"] as? Int64 ?? 0) }
            return ["groups": groups, "files": files.count, "totalBytes": recover,
                    "elapsed": Date().timeIntervalSince(started), "mode": "photos"]
        }
        let files = enumeratedFiles(duplicateRoots("photos"), minSize: max(minSize, 64 * 1024), photosOnly: true)
        var prints: [(URL, UInt64, UInt64, Int, Int, Int64)] = []
        for (i, u) in files.enumerated() {
            if cancel.cancelled { break }
            if i % 40 == 0 { progress(["phase": "重复照片", "path": "计算图片指纹", "index": i, "count": files.count]) }
            autoreleasepool {
                guard let h = dHashAndAHash(u) else { return }
                let size = (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map(Int64.init) ?? 0
                prints.append((u, h.0, h.1, h.2, h.3, size))
            }
        }
        let n = prints.count
        guard n > 1 else { return ["groups": [], "files": n, "totalBytes": Int64(0),
                                  "elapsed": Date().timeIntervalSince(started), "mode": "photos"] }
        var parent = (0..<n).map { $0 }
        func find(_ x: Int) -> Int { var x = x; while parent[x] != x { parent[x] = parent[parent[x]]; x = parent[x] }; return x }
        func union(_ a: Int, _ b: Int) { let ra = find(a), rb = find(b); if ra != rb { parent[rb] = ra } }
        for i in 0..<n {
            if cancel.cancelled { break }
            if i % 20 == 0 { progress(["phase": "重复照片", "path": "比对相似度", "index": i, "count": n]) }
            let a = prints[i]
            let ar = Double(a.3) / Double(max(1, a.4))
            for j in (i + 1)..<n {
                let b = prints[j]
                let br = Double(b.3) / Double(max(1, b.4))
                if abs(ar - br) > 0.03 { continue }
                let dd = (a.1 ^ b.1).nonzeroBitCount
                let da = (a.2 ^ b.2).nonzeroBitCount
                if dd <= 3 && da <= 4 { union(i, j) }
            }
        }
        var buckets: [Int: [Int]] = [:]
        for i in 0..<n { buckets[find(i), default: []].append(i) }
        var groups: [[String: Any]] = []
        for (_, idxs) in buckets where idxs.count > 1 {
            let ordered = idxs.sorted { a, b in
                let pa = prints[a].3 * prints[a].4, pb = prints[b].3 * prints[b].4
                if pa != pb { return pa > pb }
                let ma = (try? prints[a].0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                let mb = (try? prints[b].0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                return ma < mb
            }
            var items: [[String: Any]] = []
            var total: Int64 = 0
            for (k, idx) in ordered.enumerated() {
                let p = prints[idx]
                total += p.5
                var item: [String: Any] = ["name": p.0.lastPathComponent, "path": p.0.path,
                                           "bytes": p.5, "width": p.3, "height": p.4,
                                           "keep": k == 0]
                if k < 6 { item["thumb"] = photoThumb(p.0) }
                items.append(item)
            }
            let best = prints[ordered[0]]
            groups.append(["id": "p-\(best.1)-\(best.2)", "kind": "photos", "count": items.count,
                           "total": total, "bytes": total - best.5, "items": items])
        }
        groups.sort { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
        if groups.count > 200 { groups = Array(groups.prefix(200)) }
        let recover = groups.reduce(Int64(0)) { $0 + ($1["bytes"] as? Int64 ?? 0) }
        return ["groups": groups, "files": n, "totalBytes": recover,
                "elapsed": Date().timeIntervalSince(started), "mode": "photos"]
    }

    private func photoThumb(_ url: URL) -> String {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 120,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCache: false
              ] as CFDictionary) else { return "" }
        let rep = NSBitmapImageRep(cgImage: cg)
        let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.65])
        return data?.base64EncodedString() ?? ""
    }

    // MARK: - apps

    private func appIconData(_ path: String) -> String {
        if !Thread.isMainThread {
            return DispatchQueue.main.sync { self.appIconData(path) }
        }
        let img = NSWorkspace.shared.icon(forFile: path)
        let side = 64
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                         isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return "" }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        img.draw(in: NSRect(x: 0, y: 0, width: side, height: side),
                 from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        guard let png = rep.representation(using: .png, properties: [:]) else { return "" }
        return "data:image/png;base64," + png.base64EncodedString()
    }

    func appList(cancel: CancelToken, progress: ([String: Any]) -> Void) -> [[String: Any]] {
        var out: [[String: Any]] = []
        var seen = Set<String>()
        for dir in ["/Applications", "/System/Applications", home.appendingPathComponent("Applications").path] {
            guard let items = try? fm.contentsOfDirectory(at: URL(fileURLWithPath: dir),
                                                         includingPropertiesForKeys: [.isDirectoryKey],
                                                         options: [.skipsHiddenFiles]) else { continue }
            let apps = items.filter { $0.pathExtension.lowercased() == "app" }
            for (i, u) in apps.enumerated() {
                if cancel.cancelled { break }
                if seen.contains(u.path) { continue }
                seen.insert(u.path)
                guard let b = Bundle(url: u), let bid = b.bundleIdentifier else { continue }
                if bid == "com.sweep.app" || bid.lowercased().hasPrefix("com.apple.") { continue }
                if isProtectedBundle(bid) || isProtectedPath(u.path) { continue }
                progress(["phase": "读取应用", "path": u.lastPathComponent, "index": i, "count": apps.count])
                let name = (b.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                    ?? (b.object(forInfoDictionaryKey: "CFBundleName") as? String)
                    ?? u.deletingPathExtension().lastPathComponent
                let ver = (b.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
                let bytes = sizeKB(u.path)
                let used = (try? u.resourceValues(forKeys: [.contentAccessDateKey]))?.contentAccessDate
                let ic = appIconData(u.path)
                out.append(["path": u.path, "name": name, "bundleId": bid, "version": ver,
                            "bytes": bytes, "lastUsed": used.map { Int($0.timeIntervalSince1970) } ?? 0,
                            "icon": ic])
            }
        }
        out.sort { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
        loadLSNameCache()
        for a in out {
            if let bid = (a["bundleId"] as? String)?.lowercased(), let nm = a["name"] as? String, !nm.isEmpty {
                lsNameCache[bid] = nm
            }
        }
        saveNameCache()
        return out
    }

    private func saveNameCache() {
        try? fm.createDirectory(at: support, withIntermediateDirectories: true)
        guard let d = try? JSONSerialization.data(withJSONObject: lsNameCache) else { NSLog("SWEEP names encode fail"); return }
        try? d.write(to: lsCacheURL)
    }

    private func runTool(_ path: String, _ args: [String]) -> (out: String, err: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let o = Pipe(), e = Pipe()
        p.standardOutput = o; p.standardError = e
        do { try p.run() } catch { return ("", "") }
        let od = o.fileHandleForReading.readDataToEndOfFile()
        let ed = e.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (String(decoding: od, as: UTF8.self), String(decoding: ed, as: UTF8.self))
    }

    private func signingInfo(appPath: String) -> (team: String?, groups: [String]) {
        let info = runTool("/usr/bin/codesign", ["-dv", "--verbose=4", appPath])
        var team: String?
        for line in info.err.split(separator: "\n") where line.hasPrefix("TeamIdentifier=") {
            let t = String(line.dropFirst("TeamIdentifier=".count))
            if t != "not set" { team = t }
        }
        let ent = runTool("/usr/bin/codesign", ["-d", "--entitlements", ":-", appPath])
        var groups: [String] = []
        if let data = ent.out.data(using: .utf8),
           let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] {
            groups = (plist["com.apple.security.application-groups"] as? [String]) ?? []
            if let appId = plist["application-identifier"] as? String, let dot = appId.firstIndex(of: ".") {
                let g = String(appId[appId.index(after: dot)...])
                if !g.isEmpty && !groups.contains(g) { groups.append(g) }
            }
        }
        return (team, groups)
    }

    private func vendorToken(bundleId: String, name: String) -> String? {
        var parts = bundleId.lowercased().split(separator: ".").map(String.init)
        parts.removeAll { ["com", "org", "net", "io", "co", "me", "cn"].contains($0) }
        if let first = parts.first, first.count >= 4, first != "apple" { return first }
        let n = normalize(name)
        return n.count >= 5 ? n : nil
    }

    func appInfo(path: String) -> [String: Any]? {
        let u = URL(fileURLWithPath: path)
        guard u.pathExtension.lowercased() == "app", let b = Bundle(url: u), let raw = b.bundleIdentifier else { return nil }
        let name = (b.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (b.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? u.deletingPathExtension().lastPathComponent
        let ver = (b.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
        let used = (try? u.resourceValues(forKeys: [.contentAccessDateKey]))?.contentAccessDate
        return ["path": u.path, "name": name, "bundleId": raw, "version": ver,
                "bytes": sizeKB(u.path), "lastUsed": used.map { Int($0.timeIntervalSince1970) } ?? 0,
                "icon": appIconData(u.path)]
    }

    func leftoverCandidates(for app: [String: Any]) -> [[String: Any]] {
        let bid = (app["bundleId"] as? String ?? "").lowercased()
        let nameKey = normalize(app["name"] as? String ?? "")
        let appPath = (app["path"] as? String) ?? ""
        guard !bid.isEmpty else { return [] }
        let tier = settings.scanTier
        let signing = appPath.isEmpty ? (nil, []) : signingInfo(appPath: appPath)
        let vendor = vendorToken(bundleId: bid, name: app["name"] as? String ?? "")
        let lib = home.appendingPathComponent("Library").path
        let roots = ["Application Support", "Caches", "Containers", "Group Containers", "Preferences",
                     "LaunchAgents", "Logs", "Saved Application State", "HTTPStorages", "WebKit", "Cookies"]
        var out: [[String: Any]] = []
        var seen = Set<String>()

        func matched(_ n: String) -> (Bool, String, String) {
            let lower = n.lowercased()
            let normalized = normalize(n)
            if lower == bid || lower.hasPrefix(bid + ".") || (!nameKey.isEmpty && (normalized == nameKey || normalized.hasPrefix(nameKey))) {
                return (true, "safe", "匹配应用标识")
            }
            if tier == "strict" { return (false, "", "") }
            if lower.contains(bid) || (!nameKey.isEmpty && nameKey.count > 3 && normalized.contains(nameKey)) {
                return (true, "safe", "匹配标识或名称")
            }
            return (false, "", "")
        }

        func add(_ root: String, _ p: String, _ risk: String, _ reason: String) {
            if isExcluded(p) || seen.contains(p) || !fm.fileExists(atPath: p) { return }
            let b = sizeKB(p)
            if b <= 0 { return }
            seen.insert(p)
            let prot = isProtectedPath(p) || pathHitsProtectedBundle(p)
            out.append(["label": root, "path": p, "bytes": b, "kind": root,
                        "risk": prot ? "protected" : risk,
                        "reason": prot ? "在保护列表中" : reason,
                        "protected": prot])
        }

        // entitlement-declared app groups are high confidence
        for g in signing.1 {
            add("Group Containers", lib + "/Group Containers/" + g, "safe", "应用组 entitlement")
        }

        for root in roots {
            let path = lib + "/" + root
            guard let items = try? fm.contentsOfDirectory(atPath: path) else { continue }
            for n in items {
                let hit = matched(n)
                if hit.0 { add(root, path + "/" + n, hit.1, hit.2); continue }
                guard tier == "deep" else { continue }
                if root == "Group Containers", let team = signing.0, n.lowercased().hasPrefix(team.lowercased() + ".") {
                    add(root, path + "/" + n, "caution", "同 Team ID 的容器")
                } else if root == "Application Support", let v = vendor, v.count >= 4, normalize(n).contains(v) {
                    add(root, path + "/" + n, "caution", "同厂商名称")
                }
            }
        }
        if settings.scanTier == "deep" && settings.spotlightEvidence {
            let tokens = [app["name"] as? String ?? ""].filter { $0.count >= 5 }
            for p in spotlightPaths(tokens: tokens, exclude: seen) {
                if seen.contains(p) { continue }
                let b = sizeKB(p)
                if b <= 0 { continue }
                seen.insert(p)
                let prot = isProtectedPath(p) || pathHitsProtectedBundle(p)
                out.append(["label": "Spotlight", "path": p, "bytes": b, "kind": "Spotlight",
                            "risk": prot ? "protected" : "caution",
                            "reason": prot ? "在保护列表中" : "Spotlight 名称关联（需确认）",
                            "protected": prot])
            }
        }
        return out.sorted { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
    }

    private func spotlightPaths(tokens: [String], exclude: Set<String>) -> [String] {
        var found: [String] = []
        for token in tokens.filter({ $0.count >= 5 }).prefix(1) {
            let safe = token.replacingOccurrences(of: "\"", with: " ").trimmingCharacters(in: .whitespaces)
            if safe.isEmpty { continue }
            let query = "kMDItemFSName == \"*\(safe)*\"c"
            let r = runTool("/usr/bin/mdfind", ["-onlyin", home.path + "/Library", query])
            for line in r.out.split(separator: "\n").prefix(30) {
                let p = String(line)
                if p.contains("/Library/Containers/") || p.contains("/Library/Group Containers/") { continue }
                if p.contains("/Library/Logs/") || p.contains("/Library/Caches/") { continue }
                if !p.hasPrefix(home.path) || exclude.contains(p) || isExcluded(p) { continue }
                if !fm.fileExists(atPath: p) { continue }
                found.append(p)
                if found.count >= 6 { return found }
            }
        }
        return found
    }

    func uninstall(app: [String: Any], leftovers: [String]) -> [String: Any] {
        let appBid = (app["bundleId"] as? String) ?? ""
        if isProtectedBundle(appBid) || isProtectedPath(app["path"] as? String ?? "") {
            return ["freed": 0, "count": 0, "errors": ["该应用在保护列表中，先移除保护再卸载"]]
        }
        if let bid = (app["bundleId"] as? String)?.lowercased(), let nm = app["name"] as? String, !nm.isEmpty {
            loadLSNameCache(); lsNameCache[bid] = nm; saveNameCache()
        }
        var items: [JournalItem] = []
        var freed: Int64 = 0
        var errors: [String] = []
        let name = app["name"] as? String ?? "应用"
        if let p = app["path"] as? String {
            let bid = Bundle(path: p)?.bundleIdentifier
            var running = bid.map { NSRunningApplication.runningApplications(withBundleIdentifier: $0) } ?? []
            running += NSWorkspace.shared.runningApplications.filter {
                $0.executableURL?.path.hasPrefix(p + "/") == true
            }
            let unique = Dictionary(grouping: running, by: { $0.processIdentifier }).compactMap { $0.value.first }
            if !unique.isEmpty {
                unique.forEach { $0.terminate() }
                let deadline = Date().addingTimeInterval(2.5)
                while Date() < deadline && unique.contains(where: { !$0.isTerminated }) {
                    usleep(100_000)
                }
                if unique.contains(where: { !$0.isTerminated }) {
                    let pids = unique.filter { !$0.isTerminated }.map { $0.processIdentifier }
                    adminKill(pids)
                    let hard = Date().addingTimeInterval(2)
                    while Date() < hard && unique.contains(where: { !$0.isTerminated }) {
                        usleep(100_000)
                    }
                    if unique.contains(where: { !$0.isTerminated }) {
                        return ["freed": 0, "count": 0, "running": true,
                                "errors": ["\(name) 仍在运行，请手动退出后再试"]]
                    }
                }
            }
        }
        var paths = leftovers
        if let p = app["path"] as? String { paths.insert(p, at: 0) }
        for p in paths {
            if isProtectedPath(p) || pathHitsProtectedBundle(p) {
                errors.append("受保护：\(p)")
                continue
            }
            guard allowedTarget(p) else { errors.append(p); continue }
            guard fm.fileExists(atPath: p) else { continue }
            let b = sizeKB(p)
            let res = moveToTrash(p)
            if let dest = res.0 {
                items.append(JournalItem(original: p, trashed: dest, bytes: b))
                freed += b
            } else {
                errors.append("\(p)：\(res.1 ?? "未知错误")")
            }
        }
        let entry = JournalEntry(id: UUID().uuidString, date: Date(), kind: "uninstall",
                                 label: app["name"] as? String ?? "应用",
                                 items: items, permanent: false, undone: false)
        journal.insert(entry, at: 0)
        saveJournal()
        return ["freed": freed, "count": items.count, "journalId": entry.id, "errors": errors]
    }

    private func log(_ line: String) {
        let dir = home.appendingPathComponent("Library/Logs", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("Sweep.log")
        let stamp = ISO8601DateFormatter().string(from: Date())
        let text = "[\(stamp)] \(line)\n"
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(text.data(using: .utf8)!); try? h.close()
        } else {
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    private func moveToTrash(_ path: String) -> (String?, String?) {
        var lastError = ""
        do {
            var r: NSURL?
            try fm.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: &r)
            log("trash ok: \(path)")
            return (r?.path ?? "~/.Trash/\(path)", nil)
        } catch {
            lastError = error.localizedDescription
            log("trashItem failed: \(path) — \(error)")
        }
        let sem = DispatchSemaphore(value: 0)
        var recycled = false
        NSWorkspace.shared.recycle([URL(fileURLWithPath: path)]) { _, err in
            recycled = (err == nil)
            if let err = err { lastError = err.localizedDescription }
            sem.signal()
        }
        if sem.wait(timeout: .now() + 8) == .timedOut { log("recycle timeout: \(path)") }
        if recycled {
            log("recycle ok: \(path)")
            return ("~/.Trash/\(path)", nil)
        }
        let trash = home.appendingPathComponent(".Trash", isDirectory: true)
        let base = (path as NSString).lastPathComponent
        var dest = trash.appendingPathComponent(base)
        var i = 2
        while fm.fileExists(atPath: dest.path) {
            dest = trash.appendingPathComponent("\(base) \(i)"); i += 1
        }
        do {
            try fm.moveItem(at: URL(fileURLWithPath: path), to: dest)
            log("move ok: \(path) -> \(dest.path)")
            return (dest.path, nil)
        } catch {
            lastError = error.localizedDescription
            log("move failed: \(path) — \(error)")
        }
        let protectedContainer = path.contains("/Library/Containers/") || path.contains("/Library/Group Containers/")
        if protectedContainer && !hasFullDiskAccess() {
            log("container blocked without FDA: \(path)")
            return (nil, "需要完全磁盘访问权限：系统设置 → 隐私与安全性 → 完全磁盘访问，授权 Sweep 后重试")
        }
        let script = "on run argv\ndo shell script \"mv \" & quoted form of item 1 of argv & \" \" & quoted form of item 2 of argv with administrator privileges\nend run"
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", script, path, dest.path]
        let out = Pipe(); let errPipe = Pipe()
        p.standardOutput = out; p.standardError = errPipe
        do {
            try p.run(); p.waitUntilExit()
            if p.terminationStatus == 0 && fm.fileExists(atPath: dest.path) {
                log("admin move ok: \(path) -> \(dest.path)")
                return (dest.path, nil)
            }
            let e = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            lastError = e.isEmpty ? "管理员授权未完成" : e.trimmingCharacters(in: .whitespacesAndNewlines)
            log("admin move failed: \(path) — \(lastError)")
        } catch {
            lastError = error.localizedDescription
            log("admin spawn failed: \(path) — \(error)")
        }
        return (nil, lastError)
    }

    func runningInfo(app: [String: Any]) -> [String: Any] {
        guard let path = app["path"] as? String else { return ["count": 0, "apps": []] }
        var list: [NSRunningApplication] = []
        if let bid = Bundle(path: path)?.bundleIdentifier {
            list += NSRunningApplication.runningApplications(withBundleIdentifier: bid)
        }
        list += NSWorkspace.shared.runningApplications.filter {
            $0.executableURL?.path.hasPrefix(path + "/") == true
        }
        let unique = Dictionary(grouping: list, by: { $0.processIdentifier }).compactMap { $0.value.first }
        let items = unique.map { app -> [String: Any] in
            ["pid": app.processIdentifier,
             "name": app.localizedName ?? (app.executableURL?.lastPathComponent ?? "进程"),
             "path": app.executableURL?.path ?? ""]
        }
        return ["count": items.count, "apps": items]
    }

    private func adminKill(_ pids: [Int32]) {
        for pid in pids {
            let script = "do shell script \"kill -TERM \(pid)\" with administrator privileges"
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            p.arguments = ["-e", script]
            p.standardOutput = Pipe(); p.standardError = Pipe()
            try? p.run(); p.waitUntilExit()
        }
    }


    // MARK: - names
    func installedNameMap() -> [String: String] {
        var map: [String: String] = [:]
        for dir in ["/Applications", "/System/Applications", home.appendingPathComponent("Applications").path] {
            guard let items = try? fm.contentsOfDirectory(at: URL(fileURLWithPath: dir), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for u in items where u.pathExtension.lowercased() == "app" {
                guard let b = Bundle(url: u), let bid = b.bundleIdentifier?.lowercased() else { continue }
                let name = (b.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                    ?? (b.object(forInfoDictionaryKey: "CFBundleName") as? String)
                    ?? u.deletingPathExtension().lastPathComponent
                if !name.isEmpty { map[bid] = name }
            }
        }
        return map
    }

    private var lsCacheURL: URL { support.appendingPathComponent("names.json") }
    private var lsStampURL: URL { support.appendingPathComponent("lsindex.stamp") }

    func loadLSNameCache() {
        guard lsNameCache.isEmpty else { return }
        guard let d = try? Data(contentsOf: lsCacheURL),
              let o = try? JSONSerialization.jsonObject(with: d) as? [String: String] else { return }
        lsNameCache = o
    }

    /// Builds bundle-id → display-name index from LaunchServices once a week.
    func buildLSNameIndexIfNeeded() {
        if lsIndexing { return }
        loadLSNameCache()
        if let a = try? fm.attributesOfItem(atPath: lsStampURL.path),
           let m = a[.modificationDate] as? Date, Date().timeIntervalSince(m) < 7 * 86_400 {
            return
        }
        lsIndexing = true
        DispatchQueue.global(qos: .utility).async {
            defer { self.lsIndexing = false }
            let exe = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
            guard FileManager.default.isExecutableFile(atPath: exe) else { return }
            let p = Process()
            p.executableURL = URL(fileURLWithPath: exe)
            p.arguments = ["-dump"]
            let pipe = Pipe()
            p.standardOutput = pipe
            do { try p.run() } catch { return }
            let pid = p.processIdentifier
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 25) {
                if p.isRunning { kill(pid, SIGKILL) }
            }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            guard let text = String(data: data, encoding: .utf8) else { return }
            var out: [String: String] = self.lsNameCache
            var cur = ""
            for raw in text.split(separator: "\n") {
                let t = raw.trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("bundle id:") {
                    cur = String(t.dropFirst("bundle id:".count)).trimmingCharacters(in: .whitespaces)
                } else if t.hasPrefix("name:"), !cur.isEmpty {
                    let n = String(t.dropFirst("name:".count)).trimmingCharacters(in: .whitespaces)
                    if !n.isEmpty, out[cur.lowercased()] == nil { out[cur.lowercased()] = n }
                }
            }
            self.lsNameCache = out
            try? FileManager.default.createDirectory(at: self.support, withIntermediateDirectories: true)
            if let d = try? JSONSerialization.data(withJSONObject: out) { try? d.write(to: self.lsCacheURL) }
            try? Data().write(to: self.lsStampURL)
            self.log("names: ls index \(out.count) entries")
        }
    }

    func installedBundleIDs() -> Set<String> {
        var ids = Set<String>()
        for dir in ["/Applications", home.appendingPathComponent("Applications").path] {
            guard let items = try? fm.contentsOfDirectory(at: URL(fileURLWithPath: dir), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for u in items where u.pathExtension.lowercased() == "app" {
                if let b = Bundle(url: u), let raw = b.bundleIdentifier { let bid = raw.lowercased(); if !bid.hasPrefix("com.apple.") { ids.insert(bid) } }
            }
        }
        // vendor apps installed outside /Applications (keep this shallow: deep scans are slow and noisy)
        let vendors = ["/Library/Application Support/Microsoft/MAU2.0", "/Library/PrivilegedHelperTools"]
        for base in vendors {
            guard let items = try? fm.contentsOfDirectory(at: URL(fileURLWithPath: base), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for u in items where u.pathExtension.lowercased() == "app" {
                if let b = Bundle(url: u), let raw = b.bundleIdentifier { let bid = raw.lowercased(); if !bid.hasPrefix("com.apple.") { ids.insert(bid) } }
            }
        }
        return ids
    }

    private func duSizes(_ paths: [String]) -> [String: Int64] {
        guard !paths.isEmpty else { return [:] }
        var out: [String: Int64] = [:]
        var i = 0
        while i < paths.count {
            let chunk = Array(paths[i..<min(i + 160, paths.count)])
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/du")
            p.arguments = ["-sk"] + chunk
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = FileHandle.nullDevice
            do { try p.run() } catch { i += 160; continue }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            let text = String(decoding: data, as: UTF8.self)
            for line in text.split(separator: "\n") {
                let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
                if parts.count == 2, let kb = Int64(parts[0]) { out[parts[1]] = kb * 1024 }
            }
            i += 160
        }
        return out
    }

    func leftoverScan(cancel: CancelToken, progress: ([String: Any]) -> Void) -> [[String: Any]] {
        let t0 = Date()
        let ids = installedBundleIDs()
        log("leftover: installed ids \(ids.count) in \(String(format: "%.2f", Date().timeIntervalSince(t0)))s")
        var roots: [(String, String, String)] = []
        let lib = home.appendingPathComponent("Library").path
        for r in ["Caches", "Logs", "WebKit", "Cookies", "HTTPStorages", "Saved Application State", "LaunchAgents",
                  "Preferences", "Application Support", "Containers", "Group Containers"] {
            let risk = ["Caches", "Logs", "WebKit", "Cookies", "HTTPStorages", "Saved Application State", "LaunchAgents"].contains(r) ? "safe" : "caution"
            roots.append((lib, r, risk))
        }
        for r in ["Caches", "Logs", "LaunchAgents", "LaunchDaemons"] {
            let risk = ["Caches", "Logs", "LaunchAgents"].contains(r) ? "safe" : "caution"
            roots.append(("/Library", r, risk))
        }
        var candidates: [(String, String, String, String)] = []
        let cutoff = Date().addingTimeInterval(-86_400)
        for (base, root, risk) in roots {
            let dir = base + "/" + root
            guard let items = try? fm.contentsOfDirectory(at: URL(fileURLWithPath: dir),
                                                         includingPropertiesForKeys: [.contentModificationDateKey],
                                                         options: [.skipsHiddenFiles]) else { continue }
            for u in items {
                if cancel.cancelled { break }
                var n = u.lastPathComponent.lowercased()
                for suffix in [".savedstate", ".binarycookies", ".plist"] where n.hasSuffix(suffix) {
                    n = String(n.dropLast(suffix.count))
                }
                if n.hasPrefix("com.apple.") || n.hasPrefix("group.com.apple.") { continue }
                if !n.contains(".") { continue }
                let first = String(n.split(separator: ".").first ?? "")
                let tlds: Set<String> = ["com","org","net","io","co","me","dev","app","cn","us","uk","de","fr","jp","ru","tv","cc","xyz","info","biz","ai","gg","sh","so","to","fm","eu","ch","se","no","fi","dk","pl","nl","be","at","it","es","pt","ca","au","nz","kr","tw","hk","sg","in","br","mx","ar","za","tr","il","ae","sa"]
                if !tlds.contains(first) { continue }
                if ["log","logs","gz","plist","db","json","txt","zip","dmg"].contains(String(n.split(separator: ".").last ?? "")) { continue }
                if ["com.microsoft.autoupdate", "com.google.keystone", "com.google.googleupdater"].contains(where: { n.hasPrefix($0) }) { continue }
                if isExcluded(u.path) { continue }
                let owned = ids.contains { n == $0 || n.hasPrefix($0 + ".") || $0.hasPrefix(n + ".") }
                if owned { continue }
                if base == "/Library" {
                    let vendor = n.split(separator: ".").prefix(2).joined(separator: ".")
                    if ids.contains(where: { $0.hasPrefix(vendor + ".") }) { continue }
                }
                if let m = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate, m > cutoff { continue }
                candidates.append((root, n, u.path, risk))
            }
        }
        log("leftover: candidates \(candidates.count) collected in \(String(format: "%.2f", Date().timeIntervalSince(t0)))s")
        let sizes = duSizes(candidates.map { $0.2 })
        log("leftover: sized in \(String(format: "%.2f", Date().timeIntervalSince(t0)))s")
        var groups: [String: [String: Any]] = [:]
        for c in candidates {
            if cancel.cancelled { break }
            let b = sizes[c.2] ?? 0
            if b < 256 { continue }
            progress(["phase": "历史残留", "path": (c.2 as NSString).lastPathComponent, "index": 0, "count": 0])
            if var g = groups[c.1] {
                var items = g["items"] as? [[String: Any]] ?? []
                items.append(["label": c.0, "path": c.2, "bytes": b, "risk": c.3])
                g["items"] = items
                groups[c.1] = g
            } else {
                groups[c.1] = ["name": c.1, "risk": c.3,
                               "items": [["label": c.0, "path": c.2, "bytes": b, "risk": c.3]]]
            }
        }
        func prettify(_ id: String) -> String {
            var parts = id.split(separator: ".").map(String.init)
            if let f = parts.first?.lowercased(), ["com", "org", "net", "io", "cn"].contains(f) { parts.removeFirst() }
            if parts.count >= 2, parts[0].lowercased() == parts[1].lowercased() { parts.removeFirst() }
            return parts.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
        }
        loadLSNameCache()
        let installedNames = installedNameMap()
        var merged = lsNameCache
        for (k, v) in installedNames where merged[k] == nil { merged[k] = v }
        if merged.count != lsNameCache.count { lsNameCache = merged; saveNameCache() }
        let wanted = Set(groups.keys.map { $0.lowercased() })
        let lsNames: [String: String] = [:]
        let staticNames: [String: String] = [
                                                                        "com.openai.sky.cuaservice": "ChatGPT",
            "com.microsoft.sharepoint-mac": "SharePoint",
            "com.microsoft.syncreporter": "OneDrive 同步报告",
            "com.microsoft.onedrivestandaloneupdater": "OneDrive 更新器",
            "com.microsoft.errorreporting": "Microsoft 错误报告",
            "com.shunwang.swupdater.update": "顺网更新器",
            "org.libreoffice.script.quicklookthumbnail": "LibreOffice",
            "com.crashlytics.data": "Crashlytics"
        ]
        return groups.values.compactMap { g -> [String: Any]? in
            let items = g["items"] as? [[String: Any]] ?? []
            let bytes = items.reduce(Int64(0)) { $0 + ($1["bytes"] as? Int64 ?? 0) }
            if bytes < 512 { return nil }
            let risk = items.contains(where: { ($0["risk"] as? String) == "caution" }) ? "caution" : "safe"
            let id = (g["name"] as? String) ?? ""
            let title = staticNames[id.lowercased()] ?? lsNameCache[id.lowercased()] ?? installedNames[id.lowercased()] ?? prettify(id)
            return ["name": id, "title": title, "risk": risk, "bytes": bytes, "items": items]
        }.sorted { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
    }

    func space(cancel: CancelToken, progress: ([String: Any]) -> Void) -> [String: Any] {
        let lib = home.appendingPathComponent("Library").path
        let apps = "/Applications"
        let dirs: [(String, String, String)] = [
            (lib, "~/Library", "system"),
            (apps, "/Applications", "app"),
            (home.path + "/Documents", "~/Documents", "doc"),
            (home.path + "/Downloads", "~/Downloads", "doc"),
            (home.path + "/Pictures", "~/Pictures", "media"),
            (home.path + "/Movies", "~/Movies", "media"),
            (home.path + "/Music", "~/Music", "media"),
            (home.path + "/Desktop", "~/Desktop", "doc")
        ]
        var folders: [[String: Any]] = []
        var sums: [String: Int64] = [:]
        for (i, d) in dirs.enumerated() {
            if cancel.cancelled { break }
            progress(["phase": "统计目录", "path": d.1, "index": i, "count": dirs.count])
            let b = sizeKB(d.0)
            folders.append(["path": d.0, "label": d.1, "bytes": b, "cat": d.2])
            sums[d.2, default: 0] += b
        }
        folders.sort { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
        let used = (diskDict()["used"] as? Int64) ?? 0
        let cats: [[String: Any]] = [
            ["label": "应用", "bytes": sums["app"] ?? 0, "cat": "app"],
            ["label": "系统", "bytes": sums["system"] ?? 0, "cat": "system"],
            ["label": "文档", "bytes": sums["doc"] ?? 0, "cat": "doc"],
            ["label": "媒体", "bytes": sums["media"] ?? 0, "cat": "media"],
            ["label": "其他", "bytes": max(0, used - (sums.values.reduce(0, +))), "cat": "other"]
        ]
        return ["folders": folders, "categories": cats, "disk": diskDict(),
                "totalUsedByScan": sums.values.reduce(0, +)]
    }

    func bigFiles(threshold: Int64, cancel: CancelToken, progress: ([String: Any]) -> Void) -> [String: Any] {
        let roots = [home.path + "/Downloads", home.path + "/Documents", home.path + "/Desktop",
                     home.path + "/Movies", home.path + "/Pictures", home.path + "/Music",
                     home.path + "/Library"]
        let t0 = Date()
        let blocks = max(1, threshold / 512)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/find")
        proc.arguments = roots + ["-type", "f", "-size", "+\(blocks)c", "-print0"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return ["files": [], "total": Int64(0), "threshold": threshold] }
        progress(["phase": "查找大文件", "path": "扫描用户目录", "index": 0, "count": 1])
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        var files: [[String: Any]] = []
        var total: Int64 = 0
        for part in data.split(separator: 0) {
            if cancel.cancelled { break }
            let path = String(decoding: part, as: UTF8.self)
            if isExcluded(path) { continue }
            let u = URL(fileURLWithPath: path)
            guard let v = try? u.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]),
                  v.isRegularFile == true, let size = v.fileSize, Int64(size) >= threshold else { continue }
            let b = Int64(size)
            total += b
            files.append(["name": u.lastPathComponent, "path": path, "bytes": b,
                          "dir": u.deletingLastPathComponent().path,
                          "mtime": v.contentModificationDate.map { Int($0.timeIntervalSince1970) } ?? 0,
                          "ext": u.pathExtension.lowercased()])
            if files.count >= 2000 { break }
        }
        files.sort { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
        return ["files": files, "total": total, "threshold": threshold]
    }

    func appData() -> [String: Any] {
        let lib = home.appendingPathComponent("Library").path
        var rows: [(String, String, Int64)] = []
        for (root, isGroup) in [(lib + "/Containers", false), (lib + "/Group Containers", true)] {
            guard let names = try? fm.contentsOfDirectory(atPath: root) else { continue }
            var paths: [String] = []
            var ids: [String] = []
            for n in names {
                if n.lowercased().hasPrefix("com.apple.") { continue }
                let p = root + "/" + n
                guard fm.fileExists(atPath: p) else { continue }
                var bid = n
                if isGroup, let dot = n.firstIndex(of: "."), n[..<dot].count >= 8 {
                    bid = String(n[n.index(after: dot)...])
                }
                paths.append(p); ids.append(bid)
            }
            let sizes = duSizes(paths)
            for (i, p) in paths.enumerated() {
                if let b = sizes[p], b > 0 { rows.append((ids[i], p, b)) }
            }
        }
        rows.sort { $0.2 > $1.2 }
        let installed = installedNameMap()
        let names: [String: String] = [
            "com.tencent.xinwechat": "微信", "com.bot.neotix.doubao": "豆包",
            "com.tencent.qqmusicmac": "QQ音乐", "com.bytedance.douyin.desktop": "抖音",
            "com.kingsoft.wpsoffice.mac": "WPS Office", "org.p0deje.maccy": "Maccy"
        ]
        var apps: [[String: Any]] = []
        for (bid, path, b) in rows.prefix(30) {
            let key = bid.lowercased()
            let title = names[key] ?? installed[key] ?? prettifyBundle(bid)
            apps.append(["bundle": bid, "title": title, "path": path, "bytes": b])
        }
        return ["total": rows.reduce(Int64(0)) { $0 + $1.2 }, "apps": apps, "count": rows.count]
    }

    private func prettifyBundle(_ id: String) -> String {
        var parts = id.split(separator: ".").map(String.init)
        if let f = parts.first?.lowercased(), ["com", "org", "net", "io", "cn", "co", "me"].contains(f) { parts.removeFirst() }
        if parts.count >= 2, parts[0].lowercased() == parts[1].lowercased() { parts.removeFirst() }
        return parts.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    func fileMeta(paths: [String]) -> [String: Any] {
        var meta: [String: [String: String]] = [:]
        var icons: [String: String] = [:]
        for path in paths.prefix(120) {
            let url = URL(fileURLWithPath: path)
            let app = ownerApp(for: url)
            let appKey = app.map { iconKey(forApp: $0) } ?? ""
            let fileKey = iconKey(forFile: url)
            meta[path] = ["app": app?.deletingPathExtension().lastPathComponent ?? "",
                          "appIcon": appKey, "fileIcon": fileKey]
            for k in [appKey, fileKey] where !k.isEmpty { if icons[k] == nil, let d = iconStore[k] { icons[k] = d } }
        }
        return ["meta": meta, "icons": icons]
    }

    // MARK: - icons

    private var iconStore: [String: String] = [:]
    private var appPathCache: [String: URL] = [:]

    private func png(_ img: NSImage, _ px: CGFloat = 64) -> String? {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(px), pixelsHigh: Int(px),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        guard let rep else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        img.draw(in: NSRect(x: 0, y: 0, width: px, height: px), from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])?.base64EncodedString()
    }

    private func iconKey(forApp url: URL) -> String {
        let key = "app:" + url.path
        if iconStore[key] == nil {
            iconStore[key] = png(NSWorkspace.shared.icon(forFile: url.path))
        }
        return key
    }

    private func iconKey(forFile url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        let key = "file:" + (ext.isEmpty ? "_" : ext)
        if iconStore[key] == nil {
            iconStore[key] = png(NSWorkspace.shared.icon(forFile: url.path))
        }
        return key
    }

    private var ownerByExt: [String: URL?] = [:]
    private func ownerApp(for url: URL) -> URL? {
        let extKey = "ext:" + url.pathExtension.lowercased()
        if let r = ownerByExt[extKey] { return r }
        let r = ownerAppUncached(for: url)
        ownerByExt[extKey] = r
        return r
    }
    private func ownerAppUncached(for url: URL) -> URL? {
        let p = url.path
        var bundle: String? = nil
        if let r = p.range(of: "/Library/Containers/") {
            bundle = String(p[r.upperBound...].split(separator: "/").first ?? "")
        } else if let r = p.range(of: "/Library/Group Containers/") {
            let rest = p[r.upperBound...].split(separator: "/").first.map(String.init) ?? ""
            if let dot = rest.firstIndex(of: ".") { bundle = String(rest[rest.index(after: dot)...]) }
        }
        if let bundle, let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
            return u
        }
        if p.contains("/Library/Parallels/") {
            return NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.parallels.desktop.control")
        }
        if p.contains("GoogleUpdater") {
            return NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.google.GoogleUpdater")
        }
        let userDirs = ["/Downloads/", "/Documents/", "/Desktop/", "/Movies/", "/Pictures/", "/Music/"]
        guard userDirs.contains(where: { p.contains($0) }) else { return nil }
        let app = NSWorkspace.shared.urlForApplication(toOpen: url)
        let name = app?.deletingPathExtension().lastPathComponent ?? ""
        if ["TextEdit", "Preview", "Finder", "Quick Look"].contains(name) { return nil }
        return app
    }

    // MARK: - misc

    func reveal(path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    func openPrivacy() {
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(u)
        }
    }
}
