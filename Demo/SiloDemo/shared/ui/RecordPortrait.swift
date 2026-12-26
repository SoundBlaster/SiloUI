import CoreImage
import SiloCore
import UIKit

enum RecordPortrait {
    /// Grade once in sRGB. Both renderers get the same immutable pixels.
    static let mara: SceneImage? = {
        guard let pixels = UIImage(resource: .maraEllis).cgImage,
              let rgb = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let factor = 336 / CGFloat(pixels.width)
        let image = CIImage(cgImage: pixels)
            .applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: factor])
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0, kCIInputContrastKey: 1.12])
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0.54, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 0.93, z: 0, w: 0)
            ])
        let context = CIContext(options: [.workingColorSpace: rgb])
        return context.createCGImage(image, from: CGRect(x: 0, y: 0, width: 336, height: 336),
                                     format: .RGBA8, colorSpace: rgb).map(SceneImage.init)
    }()
}
