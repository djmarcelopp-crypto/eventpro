// Rola a roda do mouse em coordenadas globais.
// Uso: scroll <x> <y> <linhas>   (linhas positivas = para baixo)
import Foundation
import CoreGraphics

guard CommandLine.arguments.count >= 4,
      let x = Double(CommandLine.arguments[1]),
      let y = Double(CommandLine.arguments[2]),
      let lines = Int32(CommandLine.arguments[3]) else {
    FileHandle.standardError.write("uso: scroll <x> <y> <linhas>\n".data(using: .utf8)!)
    exit(2)
}
let point = CGPoint(x: x, y: y)
if let move = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left) {
    move.post(tap: .cghidEventTap)
}
usleep(100_000)
for _ in 0..<8 {
    if let e = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: -lines, wheel2: 0, wheel3: 0) {
        e.location = point
        e.post(tap: .cghidEventTap)
    }
    usleep(60_000)
}
print("scrolled \(lines) lines at \(x),\(y)")
