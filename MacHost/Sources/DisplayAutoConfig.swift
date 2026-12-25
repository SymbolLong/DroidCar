import Foundation

/// Computes the optimal macOS virtual display resolution and HiDPI mode for a
/// connected tablet based on its native panel dimensions & sustainable decoder budget.
enum DisplayAutoConfig {
    struct Recommendation: Equatable {
        /// Logical resolution string in `"WxH"` landscape form (e.g. `"1920x1200"` or `"1280x800"`).
        let resolution: String
        /// True when 2× Retina HiDPI rendering fits the tablet's native panel without shrinking
        /// the logical desktop below a comfortable workspace size.
        let hiDPI: Bool
        /// Physical pixel dimensions the virtual display will actually render.
        let physicalWidth: Int
        let physicalHeight: Int

        // Bound the backing store to 4K ultrawide-class workloads.
        var canSupersample: Bool {
            !hiDPI && max(physicalWidth, physicalHeight) <= 2560 && physicalWidth * physicalHeight <= 3_686_400
        }

        var summaryText: String {
            let formatted = resolution.replacingOccurrences(of: "x", with: " × ")
            return hiDPI ? "\(formatted) HiDPI（2× 物理 \(physicalWidth) × \(physicalHeight)）" : "\(formatted)（原生 1:1）"
        }
    }

    /// Minimum physical width to prefer 2× Retina HiDPI over 1:1 native pixels.
    /// At 2400px+ (e.g. 2560×1600, 2800×1752, 3840×2160), 1:1 macOS UI text on a
    /// tablet becomes tiny while 2× HiDPI gives a spacious ≥1200px logical desktop
    /// rendered at exact native panel sharpness (just like Apple Sidecar).
    static let hiDPIPhysicalWidthThreshold = 2400
    static let minHiDPILogicalWidth = 1200
    static let minHiDPILogicalHeight = 720

    static func recommended(panelWidth: Int, panelHeight: Int) -> Recommendation? {
        guard panelWidth > 0, panelHeight > 0 else { return nil }
        // Normalize to landscape; rotation is applied separately by DisplaySettings.resolutionSize.
        let rawW = max(panelWidth, panelHeight)
        let rawH = min(panelWidth, panelHeight)

        // Clamp into supported virtual display range and keep even dimensions (4:2:0 requirement).
        let clampedW = min(max(rawW, 640), 7680) & ~1
        let clampedH = min(max(rawH, 480), 4320) & ~1
        guard DisplaySettings.isValidCustomResolution(width: clampedW, height: clampedH) else {
            return nil
        }

        if clampedW >= hiDPIPhysicalWidthThreshold {
            let logicalW = (clampedW / 2) & ~1
            let logicalH = (clampedH / 2) & ~1
            if logicalW >= minHiDPILogicalWidth,
               logicalH >= minHiDPILogicalHeight,
               DisplaySettings.isValidCustomResolution(width: logicalW, height: logicalH) {
                return Recommendation(
                    resolution: "\(logicalW)x\(logicalH)",
                    hiDPI: true,
                    physicalWidth: logicalW * 2,
                    physicalHeight: logicalH * 2
                )
            }
        }

        return Recommendation(
            resolution: "\(clampedW)x\(clampedH)",
            hiDPI: false,
            physicalWidth: clampedW,
            physicalHeight: clampedH
        )
    }
}
