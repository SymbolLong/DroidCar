import AppKit
import Foundation

/// Pure-offline application metadata.
/// Network auto-update (Sparkle) and telemetry are intentionally absent:
/// DroidCar runs strictly inside the local network; any link shown in About
/// only opens the user's system browser on explicit click.
enum AppInfo {
    static let displayName = "安航"
    static let englishName = "DroidCar"
    static let authorName = "SymbolLong"
    static let authorURL = URL(string: "https://github.com/SymbolLong")!
    static let bundleIdentifier = "com.zhangsl.droidcar"
    static let version: String =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    static let githubReleasesText = "github.com/SymbolLong/DroidCar/releases"
    static let githubReleasesURL = URL(string: "https://github.com/SymbolLong/DroidCar/releases")!
    static let upstreamProjectName = "SideScreen v1.3.0"
    static let upstreamProjectURL = URL(string: "https://github.com/tranvuongquocdat/SideScreen/tree/1.3.0")!

    /// Loads a bundled local sponsorship QR PNG (zero network access).
    static func donateQRImage(named name: String) -> NSImage? {
        if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "donate"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }
}
