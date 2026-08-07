import Foundation
import Vision
import AppKit

// Usage: swift ocr_logo.swift <image>
// Prints recognized text in the image using Vision's VNRecognizeTextRequest.

guard CommandLine.arguments.count >= 2 else {
    print("usage: ocr_logo.swift <image>")
    exit(1)
}

let path = CommandLine.arguments[1]
guard let img = NSImage(contentsOfFile: path),
      let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    print("cannot load image")
    exit(1)
}

let request = VNRecognizeTextRequest { req, _ in
    let obs = req.results as? [VNRecognizedTextObservation] ?? []
    for o in obs {
        if let top = o.topCandidates(1).first {
            print(top.string)
        }
    }
}
request.recognitionLevel = .accurate
request.recognitionLanguages = ["pt-BR", "en-US"]

let handler = VNImageRequestHandler(cgImage: cg, options: [:])
try? handler.perform([request])
