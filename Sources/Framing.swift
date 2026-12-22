import Vision
import UIKit

enum FramingSuggester {
    /// Analiza la foto ya tomada y devuelve una versión recortada con el mejor encuadre.
    /// Se ejecuta de forma síncrona: llamar desde una cola en segundo plano.
    static func bestFramedImage(from image: UIImage) -> UIImage {
        let upright = normalizedUpright(image)
        guard let cg = upright.cgImage, let rect = suggestCrop(cg: cg) else { return upright }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let pixelRect = CGRect(x: rect.minX * w, y: rect.minY * h, width: rect.width * w, height: rect.height * h)
        guard let cropped = cg.cropping(to: pixelRect) else { return upright }
        return UIImage(cgImage: cropped, scale: upright.scale, orientation: .up)
    }

    private static func suggestCrop(cg: CGImage) -> CGRect? {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:])
        do {
            try handler.perform([request])
            guard let result = request.results?.first as? VNSaliencyImageObservation else { return nil }
            let objects = result.salientObjects ?? []
            let union = objects.reduce(objects.first?.boundingBox ?? CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6)) {
                $0.union($1.boundingBox)
            }
            return bestCrop(from: union)
        } catch {
            return nil
        }
    }

    /// Redibuja la imagen "hacia arriba" para no lidiar con metadatos de orientación al recortar.
    private static func normalizedUpright(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: image.size)) }
    }

    /// Convierte el rectángulo (coords Vision: origen abajo-izquierda) a un recorte con buen margen
    /// y relación de aspecto 3:4, en coords UIKit (origen arriba-izquierda).
    private static func bestCrop(from box: CGRect) -> CGRect {
        var rect = CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)

        let margin: CGFloat = 0.18
        rect = rect.insetBy(dx: -rect.width * margin, dy: -rect.height * margin)

        let targetRatio: CGFloat = 3.0 / 4.0
        let currentRatio = rect.width / max(rect.height, 0.001)
        if currentRatio > targetRatio {
            let newHeight = rect.width / targetRatio
            rect = rect.insetBy(dx: 0, dy: -(newHeight - rect.height) / 2)
        } else {
            let newWidth = rect.height * targetRatio
            rect = rect.insetBy(dx: -(newWidth - rect.width) / 2, dy: 0)
        }

        let maxSide: CGFloat = 0.95
        let minSide: CGFloat = 0.35
        if rect.width > maxSide || rect.height > maxSide {
            let scale = maxSide / max(rect.width, rect.height)
            rect = rect.insetBy(dx: rect.width * (1 - scale) / 2, dy: rect.height * (1 - scale) / 2)
        }
        if rect.width < minSide {
            let grow = (minSide - rect.width) / 2
            rect = rect.insetBy(dx: -grow, dy: -grow * (1 / targetRatio))
        }

        let x = min(max(rect.minX, 0), 1 - min(rect.width, 1))
        let y = min(max(rect.minY, 0), 1 - min(rect.height, 1))
        let w = min(rect.width, 1), h = min(rect.height, 1)
        return CGRect(x: max(x, 0), y: max(y, 0), width: w, height: h)
    }
}
