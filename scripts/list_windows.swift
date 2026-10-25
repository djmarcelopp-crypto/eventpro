// Lista janelas on-screen/off-screen do macOS com seus CGWindowID (somente leitura).
// Uso: winlist [filtro-dono]
import Foundation
import CoreGraphics

let filter = CommandLine.arguments.count > 1 ? CommandLine.arguments[1].lowercased() : ""
let opts: CGWindowListOption = [.optionAll]
guard let windows = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else {
    exit(1)
}
for w in windows {
    let owner = (w[kCGWindowOwnerName as String] as? String) ?? "?"
    let name = (w[kCGWindowName as String] as? String) ?? ""
    let id = (w[kCGWindowNumber as String] as? Int) ?? 0
    let layer = (w[kCGWindowLayer as String] as? Int) ?? 0
    let b = (w[kCGWindowBounds as String] as? [String: Any]) ?? [:]
    let x = (b["X"] as? Double) ?? 0
    let y = (b["Y"] as? Double) ?? 0
    let width = (b["Width"] as? Double) ?? 0
    let height = (b["Height"] as? Double) ?? 0
    let onscreen = (w[kCGWindowIsOnscreen as String] as? Bool) ?? false
    if !filter.isEmpty && !owner.lowercased().contains(filter) { continue }
    if width < 100 || height < 100 { continue }
    print("\(id)\t\(owner)\t\(name)\t\(Int(width))x\(Int(height))\t@\(Int(x)),\(Int(y))\tonscreen=\(onscreen)\tlayer=\(layer)")
}
