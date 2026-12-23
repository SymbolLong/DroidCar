import Foundation

/// Pure-offline application metadata.
/// Network auto-update (Sparkle) and clickable external links are intentionally
/// absent: DroidCar runs strictly inside the local network and updates are
/// downloaded manually from GitHub Releases.
enum AppInfo {
    static let displayName = "安航"
    static let englishName = "DroidCar"
    static let bundleIdentifier = "com.zhangsl.droidcar"
    static let version: String =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    static let githubRepoText = "github.com/SymbolLong/DroidCar"
    static let upstreamCredit = "基于 SideScreen v1.3.0 (MIT) 二次开发"
}
