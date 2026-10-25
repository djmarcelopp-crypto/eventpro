// OCR de uma imagem usando a Vision framework (macOS). Somente leitura.
//
// Uso: ocr <imagem.png>
// Imprime cada linha reconhecida com a posição vertical aproximada, para que a
// leitura do texto preserve a ordem visual da tela.
import Foundation
import Vision
import AppKit

guard CommandLine.arguments.count > 1 else {
    FileHandle.standardError.write("uso: ocr <imagem>\n".data(using: .utf8)!)
    exit(2)
}

let path = CommandLine.arguments[1]
guard let image = NSImage(contentsOfFile: path),
      let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    FileHandle.standardError.write("não abriu a imagem: \(path)\n".data(using: .utf8)!)
    exit(1)
}

let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.usesLanguageCorrection = true
request.recognitionLanguages = ["pt-BR", "en-US"]

let handler = VNImageRequestHandler(cgImage: cg, options: [:])
do {
    try handler.perform([request])
} catch {
    FileHandle.standardError.write("erro no OCR: \(error)\n".data(using: .utf8)!)
    exit(1)
}

guard let results = request.results else { exit(0) }

var lines: [(y: Double, x: Double, text: String)] = []
for obs in results {
    guard let best = obs.topCandidates(1).first else { continue }
    let box = obs.boundingBox
    lines.append((y: Double(1 - box.origin.y), x: Double(box.origin.x), text: best.string))
}
lines.sort { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
for line in lines {
    print(String(format: "%.3f\t%.3f\t%@", line.y, line.x, line.text))
}
