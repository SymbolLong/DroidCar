import Foundation
import CoreImage
import AppKit

enum QRRenderer {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    /// Renders the given pairing URL as a pixel-aligned, razor-sharp QR code NSImage
    /// of the requested side length (in points). Returns nil if encoding fails.
    static func render(url: String, size: CGFloat = 220) -> NSImage? {
        guard let data = url.data(using: .utf8) else { return nil }
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        // Level L (7% redundancy) is plenty for clean on-screen scanning and lowers
        // module density so tablet cameras resolve each cell reliably.
        filter.setValue("L", forKey: "inputCorrectionLevel")
        guard let ciImage = filter.outputImage, ciImage.extent.width > 0 else { return nil }

        // Use an integer pixel scale at >=2x backing resolution so every QR module
        // has uniform pixel width with zero fractional rounding distortion.
        let intScale = max(1, Int(ceil((size * 2.0) / ciImage.extent.width)))
        let scaled = ciImage
            .samplingNearest()
            .transformed(by: CGAffineTransform(scaleX: CGFloat(intScale), y: CGFloat(intScale)))

        let pixelRect = scaled.extent.integral
        if let cgImage = context.createCGImage(scaled, from: pixelRect) {
            return NSImage(cgImage: cgImage, size: NSSize(width: size, height: size))
        }

        // Fallback if GPU context creation is unavailable (e.g. headless CI).
        let rep = NSCIImageRep(ciImage: scaled)
        let nsImage = NSImage(size: NSSize(width: size, height: size))
        nsImage.addRepresentation(rep)
        return nsImage
    }
}
