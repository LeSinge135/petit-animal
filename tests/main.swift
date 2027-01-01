// Essaie le détourage sur une vraie photo (chat « Chelsea », domaine public CC0).
import AppKit
let source = NSImage(contentsOfFile: "tests/chat.jpg")!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let output = try Cutout.make(from: source)
let box = Cutout.opaqueBox(output)
print("entrée \(source.width)x\(source.height), sortie \(output.width)x\(output.height), vide : \(box?.hadTransparency ?? false)")
try NSBitmapImageRep(cgImage: output).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "captures/detourage.png"))
