// Clica (ou move) em coordenadas globais da tela. Somente interação com a UI.
// Uso: click <x> <y> [cliques]
import Foundation
import CoreGraphics

guard CommandLine.arguments.count >= 3,
      let x = Double(CommandLine.arguments[1]),
      let y = Double(CommandLine.arguments[2]) else {
    FileHandle.standardError.write("uso: click <x> <y> [n]\n".data(using: .utf8)!)
    exit(2)
}
let clicks = CommandLine.arguments.count > 3 ? (Int(CommandLine.arguments[3]) ?? 1) : 1
let point = CGPoint(x: x, y: y)

if let move = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left) {
    move.post(tap: .cghidEventTap)
}
usleep(120_000)
for i in 1...max(clicks, 1) {
    let downType: CGEventType = .leftMouseDown
    let upType: CGEventType = .leftMouseUp
    if let down = CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: point, mouseButton: .left) {
        down.setIntegerValueField(.mouseEventClickState, value: Int64(i))
        down.post(tap: .cghidEventTap)
    }
    usleep(40_000)
    if let up = CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: point, mouseButton: .left) {
        up.setIntegerValueField(.mouseEventClickState, value: Int64(i))
        up.post(tap: .cghidEventTap)
    }
    usleep(80_000)
}
print("click \(x),\(y) x\(clicks)")
