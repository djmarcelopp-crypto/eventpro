import Foundation
import PDFKit
import AppKit

// Usage: swift render_all.swift <input.pdf> <output_prefix>
// Renders every page of the PDF to a PNG at <output_prefix>_page<N>.png

guard CommandLine.arguments.count >= 3,
      let doc = PDFDocument(url: URL(fileURLWithPath: CommandLine.arguments[1]))
else {
    print("usage: render_all.swift <input.pdf> <output_prefix>")
    exit(1)
}

let prefix = CommandLine.arguments[2]
let pageCount = doc.pageCount
print("Rendering \(pageCount) page(s) -> \(prefix)_pageN.png")

for i in 0..<pageCount {
    guard let page = doc.page(at: i) else { continue }
    let bounds = page.bounds(for: .mediaBox)
    let scale: CGFloat = 2.0
    let w = Int(bounds.width * scale)
    let h = Int(bounds.height * scale)
    let img = page.thumbnail(of: NSSize(width: w, height: h), for: .mediaBox)
    guard let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        print("  page \(i+1): failed to render")
        continue
    }
    let out = "\(prefix)_page\(i+1).png"
    try? png.write(to: URL(fileURLWithPath: out))
    print("  page \(i+1): ok \(w)x\(h)")
}
