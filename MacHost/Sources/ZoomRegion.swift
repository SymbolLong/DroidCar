import CoreGraphics
import Foundation

/// Normalized, unmirrored desktop coordinates. The wire uses big endian Float32.
struct ZoomRegion: Equatable {
    let id: UInt32
    let x: CGFloat
    let y: CGFloat
    let span: CGFloat

    static func parse(_ payload: Data) -> ZoomRegion? {
        guard payload.count == 16 else { return nil }
        func word(_ offset: Int) -> UInt32 {
            payload.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self).bigEndian }
        }
        let id = word(0)
        let x = Float(bitPattern: word(4))
        let y = Float(bitPattern: word(8))
        let span = Float(bitPattern: word(12))
        guard id != 0, (0.25...1).contains(span),
              (0...1).contains(x), (0...1).contains(y),
              x + span <= 1.00001, y + span <= 1.00001 else { return nil }
        return ZoomRegion(id: id, x: CGFloat(x), y: CGFloat(y), span: CGFloat(span))
    }

    func rect(in size: CGSize) -> CGRect {
        let limit: CGFloat = 1 - span
        let left = min(x, limit) * size.width
        let top = min(y, limit) * size.height
        return CGRect(x: left, y: top,
               width: size.width * span, height: size.height * span)
    }
}
