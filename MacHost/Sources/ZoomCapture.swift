import Foundation
@preconcurrency import ScreenCaptureKit
import CoreVideo

/// A short-lived, independent stream. Never resize or interrupt the preview decoder.
final class ZoomCapture: NSObject, SCStreamOutput, SCStreamDelegate {
    private let encoder: VideoEncoder
    private var stream: SCStream?
    private var startup: Task<Void, Never>?
    private let queue = DispatchQueue(label: "DroidCar.detail", qos: .userInteractive)
    private var lastTime: UInt64 = 0
    private var lastFrame: CVPixelBuffer?

    init(width: Int, height: Int, codec: StreamCodec, fps: Int, bitrate: Int) {
        encoder = VideoEncoder(width: width, height: height, codec: codec,
                               bitrateMbps: bitrate, frameRate: fps)
    }

    func start(display: SCDisplay, rect: CGRect, width: Int, height: Int, fps: Int,
               send: @escaping (Data, Bool) -> Void) throws {
        guard encoder.hasSession else { return }
        let config = SCStreamConfiguration()
        config.width = width
        config.height = height
        config.sourceRect = rect
        config.scalesToFit = true
        config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(fps))
        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        config.showsCursor = true
        config.queueDepth = 3
        config.capturesAudio = false
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let capture = SCStream(filter: filter, configuration: config, delegate: self)
        try capture.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        encoder.onEncodedFrame = { data, _, sync in send(data, sync) }
        encoder.requestKeyframe()
        stream = capture
        startup = Task {
            do {
                try await capture.startCapture()
                debugLog("Zoom capture: \(rect) points -> \(width)x\(height) @ \(fps)")
            } catch { debugLog("Zoom capture unavailable: \(error)") }
        }
    }

    func stop() {
        guard let capture = stream else { return }
        stream = nil
        let pending = startup
        startup = nil
        Task {
            await pending?.value
            try? await capture.stopCapture()
            try? capture.removeStreamOutput(self, type: .screen)
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        debugLog("Zoom capture stopped: \(error)")
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        let now = DispatchTime.now().uptimeNanoseconds
        if let frame = CMSampleBufferGetImageBuffer(sample) {
            lastFrame = frame
        } else if now - lastTime < 900_000_000 { return }
        guard let frame = lastFrame else { return }
        lastTime = now
        encoder.encode(pixelBuffer: frame, presentationTimeStamp: CMSampleBufferGetPresentationTimeStamp(sample))
    }
}
