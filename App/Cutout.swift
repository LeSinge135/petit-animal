import CoreGraphics
import CoreImage
import Foundation
import Vision

/// Détoure le sujet d'une image, sur l'appareil. Rien n'est envoyé sur Internet.
enum Cutout {
    enum Failure: Error { case noSubject }

    static func make(from image: CGImage) throws -> CGImage {
        // Un PNG déjà détouré est gardé tel quel, sans ses bords vides.
        if let box = opaqueBox(image), box.hadTransparency {
            guard let cropped = image.cropping(to: box.rect) else { throw Failure.noSubject }
            return cropped
        }
        let handler = VNImageRequestHandler(cgImage: image)
        let request = VNGenerateForegroundInstanceMaskRequest()
        try handler.perform([request])
        guard let result = request.results?.first, !result.allInstances.isEmpty else { throw Failure.noSubject }
        let buffer = try result.generateMaskedImage(ofInstances: result.allInstances, from: handler, croppedToInstancesExtent: true)
        let ci = CIImage(cvPixelBuffer: buffer)
        guard let output = CIContext().createCGImage(ci, from: ci.extent) else { throw Failure.noSubject }
        return output
    }

    /// Le cadre de ce qui est visible, et si l'image avait vraiment du vide (2 % au moins).
    static func opaqueBox(_ image: CGImage) -> (rect: CGRect, hadTransparency: Bool)? {
        let scale = min(1, 200 / CGFloat(max(image.width, image.height)))
        let width = max(1, Int(CGFloat(image.width) * scale)), height = max(1, Int(CGFloat(image.height) * scale))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        var minX = width, minY = height, maxX = -1, maxY = -1, empty = 0
        for y in 0..<height {
            for x in 0..<width {
                if pixels[(y * width + x) * 4 + 3] < 20 { empty += 1; continue }
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { return nil }
        let rect = CGRect(x: CGFloat(minX) / scale, y: CGFloat(minY) / scale,
                          width: CGFloat(maxX - minX + 1) / scale, height: CGFloat(maxY - minY + 1) / scale)
            .intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return (rect, empty * 50 > width * height)
    }
}
