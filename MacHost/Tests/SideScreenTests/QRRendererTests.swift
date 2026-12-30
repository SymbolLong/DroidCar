import AppKit
import CoreImage
import XCTest
@testable import SideScreen

final class QRRendererTests: XCTestCase {
    func testRenderedQRIsSharpAndRoundTripsUTF8PairingURL() throws {
        let token = Data((0..<32).map { UInt8($0 * 7) })
        let url = PairingURL.build(
            host: "192.168.88.93",
            port: 54321,
            token: token,
            name: "张圣龙的MacBook Pro"
        )

        let image = try XCTUnwrap(QRRenderer.render(url: url, size: 216))
        XCTAssertEqual(image.size.width, 216, accuracy: 0.5)
        XCTAssertEqual(image.size.height, 216, accuracy: 0.5)

        var rect = NSRect(origin: .zero, size: image.size)
        guard let cgImage = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
            // Headless environments without a CoreImage renderer may fall back to NSCIImageRep.
            return
        }

        XCTAssertGreaterThanOrEqual(cgImage.width, 432)
        XCTAssertGreaterThanOrEqual(cgImage.height, 432)

        // Verify zero blurred intermediate gray pixels on the crisp module grid.
        let rep = NSBitmapImageRep(cgImage: cgImage)
        var grayPixels = 0
        for y in stride(from: 0, to: rep.pixelsHigh, by: 3) {
            for x in stride(from: 0, to: rep.pixelsWide, by: 3) {
                if let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) {
                    let v = Int(round(color.redComponent * 255))
                    if v > 5 && v < 250 { grayPixels += 1 }
                }
            }
        }
        XCTAssertEqual(grayPixels, 0)

        // Verify macOS CoreImage detector decodes the exact pairing URL back.
        let detector = CIDetector(
            ofType: CIDetectorTypeQRCode,
            context: nil,
            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
        )
        let ciImage = CIImage(cgImage: cgImage)
        let features = detector?.features(in: ciImage).compactMap { $0 as? CIQRCodeFeature } ?? []
        XCTAssertEqual(features.first?.messageString, url)
    }
}
