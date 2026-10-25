import Foundation
import CoreGraphics

// Arrasta o mouse de (x1,y1) até (x2,y2) em passos — usado para mover e
// redimensionar a janela do app durante a conferência visual.
let a = CommandLine.arguments
guard a.count >= 5,
      let x1 = Double(a[1]), let y1 = Double(a[2]),
      let x2 = Double(a[3]), let y2 = Double(a[4]) else {
  FileHandle.standardError.write("uso: drag x1 y1 x2 y2\n".data(using: .utf8)!)
  exit(2)
}

func post(_ type: CGEventType, _ p: CGPoint) {
  if let e = CGEvent(mouseEventSource: nil, mouseType: type,
                     mouseCursorPosition: p, mouseButton: .left) {
    e.post(tap: .cghidEventTap)
  }
}

post(.mouseMoved, CGPoint(x: x1, y: y1))
usleep(200_000)
post(.leftMouseDown, CGPoint(x: x1, y: y1))
usleep(150_000)
let steps = 24
for i in 1...steps {
  let t = Double(i) / Double(steps)
  post(.leftMouseDragged, CGPoint(x: x1 + (x2 - x1) * t, y: y1 + (y2 - y1) * t))
  usleep(18_000)
}
usleep(150_000)
post(.leftMouseUp, CGPoint(x: x2, y: y2))
usleep(250_000)
