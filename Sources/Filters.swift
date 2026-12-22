import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

enum FilterKind: String, CaseIterable, Identifiable {
    case original, vivo, calido, frio, blancoYNegro, sepia, dramatico, vintage, mate, altoContraste, cafe

    var id: String { rawValue }

    var name: String {
        switch self {
        case .original: return "Original"
        case .vivo: return "Vivo"
        case .calido: return "Cálido"
        case .frio: return "Frío"
        case .blancoYNegro: return "Blanco y negro"
        case .sepia: return "Sepia"
        case .dramatico: return "Dramático"
        case .vintage: return "Vintage"
        case .mate: return "Mate"
        case .altoContraste: return "Alto contraste"
        case .cafe: return "Café"
        }
    }

    func apply(to input: CIImage) -> CIImage {
        switch self {
        case .original:
            return input

        case .vivo:
            let f = CIFilter.colorControls()
            f.inputImage = input; f.saturation = 1.45; f.contrast = 1.08; f.brightness = 0.02
            return f.outputImage ?? input

        case .calido:
            let f = CIFilter.temperatureAndTint()
            f.inputImage = input; f.neutral = CIVector(x: 5800, y: 0); f.targetNeutral = CIVector(x: 7200, y: 10)
            return f.outputImage ?? input

        case .frio:
            let f = CIFilter.temperatureAndTint()
            f.inputImage = input; f.neutral = CIVector(x: 6500, y: 0); f.targetNeutral = CIVector(x: 5200, y: -8)
            return f.outputImage ?? input

        case .blancoYNegro:
            let f = CIFilter.photoEffectNoir()
            f.inputImage = input
            return f.outputImage ?? input

        case .sepia:
            let f = CIFilter.sepiaTone()
            f.inputImage = input; f.intensity = 0.85
            return f.outputImage ?? input

        case .dramatico:
            let base = CIFilter.photoEffectTransfer()
            base.inputImage = input
            let c = CIFilter.colorControls()
            c.inputImage = base.outputImage ?? input; c.contrast = 1.25; c.saturation = 1.05; c.brightness = -0.03
            let v = CIFilter.vignette()
            v.inputImage = c.outputImage; v.intensity = 0.9; v.radius = 1.8
            return v.outputImage ?? input

        case .vintage:
            let sep = CIFilter.sepiaTone(); sep.inputImage = input; sep.intensity = 0.35
            let c = CIFilter.colorControls()
            c.inputImage = sep.outputImage ?? input; c.contrast = 0.92; c.saturation = 0.85
            let v = CIFilter.vignette(); v.inputImage = c.outputImage; v.intensity = 0.7; v.radius = 1.6
            return v.outputImage ?? input

        case .mate:
            let f = CIFilter.toneCurve()
            f.inputImage = input
            f.point0 = CGPoint(x: 0, y: 0.08)
            f.point1 = CGPoint(x: 0.25, y: 0.30)
            f.point2 = CGPoint(x: 0.5, y: 0.52)
            f.point3 = CGPoint(x: 0.75, y: 0.74)
            f.point4 = CGPoint(x: 1, y: 0.92)
            let c = CIFilter.colorControls()
            c.inputImage = f.outputImage ?? input; c.saturation = 0.9
            return c.outputImage ?? input

        case .altoContraste:
            let f = CIFilter.colorControls()
            f.inputImage = input; f.contrast = 1.5; f.saturation = 1.1
            return f.outputImage ?? input

        case .cafe:
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = input; temp.neutral = CIVector(x: 6000, y: 0); temp.targetNeutral = CIVector(x: 7600, y: 15)
            let sep = CIFilter.sepiaTone(); sep.inputImage = temp.outputImage ?? input; sep.intensity = 0.25
            let c = CIFilter.colorControls()
            c.inputImage = sep.outputImage ?? input; c.contrast = 1.1; c.saturation = 1.05; c.brightness = 0.01
            let v = CIFilter.vignette(); v.inputImage = c.outputImage; v.intensity = 0.5; v.radius = 2.0
            return v.outputImage ?? input
        }
    }
}

enum FilterEngine {
    private static let context = CIContext()

    static func render(_ kind: FilterKind, on image: UIImage) -> UIImage {
        guard let ci = CIImage(image: image) else { return image }
        let output = kind.apply(to: ci)
        guard let cg = context.createCGImage(output, from: ci.extent) else { return image }
        return UIImage(cgImage: cg, scale: image.scale, orientation: image.imageOrientation)
    }

    static func thumbnail(_ kind: FilterKind, base: UIImage) -> UIImage {
        render(kind, on: base)
    }

    /// Heurística simple sobre brillo y saturación promedio para sugerir 3 filtros afines a la foto.
    static func recommended(for image: UIImage) -> [FilterKind] {
        guard let ci = CIImage(image: image) else { return [.vivo, .cafe, .dramatico] }
        let avgFilter = CIFilter.areaAverage()
        avgFilter.inputImage = ci
        avgFilter.extent = ci.extent
        guard let out = avgFilter.outputImage else { return [.vivo, .cafe, .dramatico] }
        var bitmap = [UInt8](repeating: 0, count: 4)
        context.render(out, toBitmap: &bitmap, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                        format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        let r = CGFloat(bitmap[0]) / 255, g = CGFloat(bitmap[1]) / 255, b = CGFloat(bitmap[2]) / 255
        let brightness = (r + g + b) / 3
        let saturation = (max(r, g, b) - min(r, g, b))

        if saturation < 0.12 {
            return [.vivo, .cafe, .calido]
        } else if brightness < 0.32 {
            return [.dramatico, .altoContraste, .blancoYNegro]
        } else if brightness > 0.72 {
            return [.mate, .frio, .vintage]
        } else {
            return [.vivo, .cafe, .dramatico]
        }
    }
}
