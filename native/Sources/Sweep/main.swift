import AppKit

let args = CommandLine.arguments
if args.contains("--selftest") {
    let e = Engine.shared
    print("version:", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev")
    print("disk:", e.diskDict())
    print("permission:", e.hasFullDiskAccess())
    let t0 = Date()
    let r = e.scan(cancel: CancelToken()) { _ in }
    let cats = (r["categories"] as? [[String: Any]]) ?? []
    print(String(format: "scan: %d cats, %.1f MB, %.2fs", cats.count,
                 Double((r["totalBytes"] as? Int64) ?? 0) / 1_048_576.0,
                 Date().timeIntervalSince(t0)))
    for c in cats.prefix(8) {
        print(" -", c["id"] ?? "", c["title"] ?? "", (c["bytes"] as? Int64) ?? 0, "bytes")
    }
    let apps = e.appList(cancel: CancelToken()) { _ in }
    print("apps:", apps.count)
    exit(0)
}

if args.contains("--leftovers") {
    let e = Engine.shared
    let t0 = Date()
    let rows = e.leftoverScan(cancel: CancelToken()) { info in
        if let name = info["name"] as? String { print("progress:", name) }
    }
    let total = rows.reduce(Int64(0)) { $0 + (($1["bytes"] as? Int64) ?? 0) }
    print(String(format: "leftovers: %d groups, %.1f MB, %.2fs", rows.count, Double(total)/1_048_576.0, Date().timeIntervalSince(t0)))
    for r in rows.prefix(12) { print(" -", r["name"] ?? "", r["bytes"] ?? 0, r["risk"] ?? "") }
    exit(0)
}

if args.contains("--test-trash") {
    let e = Engine.shared
    let fm = FileManager.default
    let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("build/selftest-\(UUID().uuidString)")
    try? fm.createDirectory(at: base, withIntermediateDirectories: true)
    let file = base.appendingPathComponent("payload.txt")
    try? "sweep".write(to: file, atomically: true, encoding: .utf8)
    print("before:", fm.fileExists(atPath: base.path))
    let r = e.trashPaths([base.path])
    print("trash:", r["count"] ?? -1, r["freed"] ?? -1, "errors:", r["errors"] ?? [])
    print("after:", fm.fileExists(atPath: base.path))
    if let jid = r["journalId"] as? String {
        let u = e.undo(journalId: jid)
        print("undo:", u)
        print("restored:", fm.fileExists(atPath: file.path))
    }
    try? fm.removeItem(at: base)
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
