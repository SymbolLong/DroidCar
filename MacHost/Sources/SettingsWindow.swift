import Cocoa
import SwiftUI

// MARK: - Frosted GroupBox Component

struct FrostedGroupBox<Content: View, Trailing: View>: View {
    let title: String
    var icon: String?
    @ViewBuilder let content: Content
    @ViewBuilder let trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.accentColor)
                }
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                trailing
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
    }
}

extension FrostedGroupBox where Trailing == EmptyView {
    init(title: String, icon: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
        self.trailing = EmptyView()
    }
}

// MARK: - Visual Effect Blur

struct VisualEffectBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode
    var state: NSVisualEffectView.State = .active

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

// MARK: - Settings View

/// The pages of the settings window, in sidebar order.
enum SettingsPane: String, CaseIterable, Identifiable {
    case overview, display, general, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "概览"
        case .display: return "显示"
        case .general: return "通用"
        case .about: return "关于"
        }
    }

    var icon: String {
        switch self {
        case .overview: return "house"
        case .display: return "display"
        case .general: return "gearshape"
        case .about: return "info.circle"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings: DisplaySettings
    @State private var showResetConfirmation = false
    @State private var headerHovered = false

    private var pane: SettingsPane { settings.selectedPane }
    // Plain strings for the custom resolution fields: TextField(value:format:)
    // only commits on Return/focus-loss, so clicking Apply read stale values,
    // and .number formatting injected locale grouping separators ("1,200").
    @State private var customWidthText = ""
    @State private var customHeightText = ""
    @State private var daemonEnabled = false

    private var customWidthValue: Int? { Int(customWidthText.trimmingCharacters(in: .whitespaces)) }
    private var customHeightValue: Int? { Int(customHeightText.trimmingCharacters(in: .whitespaces)) }
    private var customResolutionValid: Bool {
        guard let w = customWidthValue, let h = customHeightValue else { return false }
        return DisplaySettings.isValidCustomResolution(width: w, height: h)
    }

    static let sidebarWidth: CGFloat = 236
    /// The width of the old single-column window, so every box lays out
    /// exactly as it always has.
    static let contentWidth: CGFloat = 480
    static let windowHeight: CGFloat = 768
    /// The size the window opens at; also its narrowest. The content column
    /// may grow to `maxContentWidth` when the window is dragged wider.
    static var windowSize: NSSize { NSSize(width: sidebarWidth + 1 + contentWidth, height: windowHeight) }
    static let maxContentWidth: CGFloat = 700
    static let minWindowHeight: CGFloat = 520
    static var minWindowSize: NSSize { NSSize(width: windowSize.width, height: minWindowHeight) }
    static var maxWindowSize: NSSize { NSSize(width: sidebarWidth + 1 + maxContentWidth, height: 1100) }

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .sidebar, blendingMode: .behindWindow)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top band: who we are on the left, the page's name on the
                // right. (The connection is chosen on the Display page.)
                HStack(spacing: 0) {
                    sidebarHeader
                        .frame(width: Self.sidebarWidth)

                    Rectangle()
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: 1)

                    HStack(spacing: 10) {
                        Image(systemName: pane.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.accentColor)
                            .frame(width: 26)
                        Text(pane.title)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                        Spacer(minLength: 0)
                        ServerStatusHeaderButton(settings: settings)
                    }
                    .padding(.horizontal, 20)
                    .frame(minWidth: Self.contentWidth, maxWidth: .infinity)
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(.ultraThinMaterial)

                Rectangle()
                    .fill(Color.primary.opacity(0.06))
                    .frame(height: 1)

                HStack(spacing: 0) {
                    sidebar
                        .frame(width: Self.sidebarWidth)

                    Rectangle()
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: 1)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            paneContent
                        }
                        .padding(20)
                    }
                    .frame(minWidth: Self.contentWidth, maxWidth: .infinity)
                    // A fresh scroll position for every page.
                    .id(pane)
                }
            }

            // Resize grip: the window can be dragged bigger, say so.
            ResizeGrip()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(5)
                .allowsHitTesting(false)
        }
        .frame(minWidth: Self.windowSize.width, maxWidth: Self.maxWindowSize.width,
               minHeight: Self.minWindowHeight, maxHeight: Self.maxWindowSize.height)
    }

    private func select(_ item: SettingsPane) {
        // No animation: a page is several frosted boxes, and animating the
        // swap re-lays them out on every frame.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { settings.selectedPane = item }
    }

    // MARK: - Top band and sidebar

    private var sidebarHeader: some View {
        // App identity: logo, name, version, slogan. Clicking it opens About.
        Button(action: { select(.about) }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .shadow(color: Color.black.opacity(0.25), radius: 8, y: 4)
                        .scaleEffect(headerHovered ? 1.05 : 1)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(AppInfo.displayName)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .fixedSize()
                            LanBadge()
                        }
                        Text("DroidCar v\(AppInfo.version)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                Text("将 Android 平板变为 Mac 的局域网副屏")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("关于安航 (DroidCar)")
        .animation(.spring(response: 0.3), value: headerHovered)
        .onHover { headerHovered = $0 }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 16)
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            VStack(spacing: 3) {
                ForEach(SettingsPane.allCases) { item in
                    SidebarItem(pane: item, isSelected: pane == item) { select(item) }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)

            Spacer(minLength: 0)
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Pages

    @ViewBuilder
    private var paneContent: some View {
        switch pane {
        case .overview: overviewPane
        case .display: displayPane
        case .general: generalPane
        case .about: AboutContent()
        }
    }

    @ViewBuilder
    private var overviewPane: some View {
        // Status
        FrostedGroupBox(title: "运行状态", icon: "checkmark.circle") {
            VStack(alignment: .leading, spacing: 12) {
                StatusRow(title: "虚拟显示器",
                          status: settings.displayCreated ? "已创建" : "未创建",
                          color: settings.displayCreated ? .green : .secondary,
                          hint: "macOS 虚拟扩展显示器。点击「启动服务」后创建，并将画面传输至平板。")
                StatusRow(title: "客户端连接",
                          status: settings.clientConnected ? "已连接" : "未连接",
                          color: settings.clientConnected ? .green : .secondary,
                          hint: "Android 端安航当前是否已建立投屏会话。")
                StatusRow(
                    title: ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 ? "屏幕与系统音频录制" : "屏幕录制权限",
                    status: settings.hasScreenRecordingPermission ? "已授权" : "必需",
                    color: settings.hasScreenRecordingPermission ? .green : .red,
                    hint: "采集虚拟显示器画面所需的 macOS 隐私权限。请在「系统设置 → 隐私与安全性 → 屏幕录制」中允许。"
                )
                StatusRow(title: "辅助功能权限",
                          status: settings.hasAccessibilityPermission ? "已授权" : "可选",
                          color: settings.hasAccessibilityPermission ? .green : .orange,
                          hint: "可选权限。仅在需要通过平板触控操作 Mac 时开启；关闭时仍可正常显示副屏。")
                if settings.isRunning {
                    StatusRow(title: "采集方式",
                              status: settings.captureMethod,
                              color: settings.captureMethod.contains("回退") ? .orange : .green,
                              hint: "当前采集虚拟显示器使用的 macOS 接口。SCStream 为默认高效路径；异常时会自动回退到 CGDisplayStream。")
                }

                // Mode-aware contextual rows
                Divider().padding(.vertical, 4)
                if settings.connectionMode == .usb {
                    StatusRow(title: "ADB 工具",
                              status: settings.adbInstalled ? "已安装" : "未安装",
                              color: settings.adbInstalled ? .green : .red,
                              hint: "USB 模式通过 `adb reverse` 建立有线隧道，需要本机存在 `adb` 命令（会检查 Homebrew、/usr/local/bin、Android SDK 及 PATH）。")
                    if !settings.adbInstalled {
                        Text("brew install android-platform-tools")
                            .font(.system(size: 10, design: .monospaced))
                            .padding(6)
                            .background(Color.black.opacity(0.08))
                            .cornerRadius(4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    StatusRow(title: "ADB 端口转发",
                              status: settings.adbReverseConfigured ? "正常" : "等待中",
                              color: settings.adbReverseConfigured ? .green : .orange,
                              hint: "检查 `adb reverse tcp:\(settings.port) tcp:\(settings.port)` 是否已生效。启动服务后会自动配置。")
                    StatusRow(title: "USB 设备",
                              status: settings.usbDeviceConnected ? "已检测到" : "未检测到",
                              color: settings.usbDeviceConnected ? .green : .red,
                              hint: "通过 USB 连接并已允许「USB 调试」的 Android 设备。")
                } else {
                    StatusRow(title: "局域网状态",
                              status: settings.wifiConnected ? "已连接" : "未连接",
                              color: settings.wifiConnected ? .green : .red,
                              hint: "仅检查本机是否存在有效的私有局域网 IPv4 地址，不会探测或访问任何外网地址。无需互联网连接。")
                    StatusRow(title: "局域网监听",
                              status: settings.listeningAddress.map { "\($0):\(settings.port)" } ?? "—",
                              color: settings.listeningAddress != nil ? .green : .secondary,
                              hint: "仅接受同一局域网私有 IP 的入站连接，自动拒绝 VPN 与公网来源。切换网络后请重新扫码或输入新地址。")
                }

                if !settings.hasScreenRecordingPermission {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text(ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 ? "需要屏幕与系统音频录制权限" : "需要屏幕录制权限")
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text(ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26
                            ? "采集虚拟显示器需要此权限。请前往「系统设置 > 隐私与安全性 > 屏幕与系统音频录制」勾选安航。"
                            : "采集虚拟显示器需要此权限，请前往系统设置授予权限。")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Button(action: {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                        }) {
                            HStack {
                                Image(systemName: "gear")
                                Text("打开系统设置")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }

                if !settings.displaysHaveSeparateSpaces {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text("全屏应用时平板可能黑屏")
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text("当前系统关闭了「显示器具有单独的空间」，导致任意应用全屏时 macOS 会黑掉其他屏幕（含副屏）。请在「系统设置 → 桌面与程序坞 → 调度中心」中开启，并注销重新登录。")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(action: {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!)
                        }) {
                            HStack {
                                Image(systemName: "gear")
                                Text("打开系统设置")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }

                if !settings.hasAccessibilityPermission {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "hand.tap.fill")
                                .foregroundColor(.blue)
                            Text("启用触控操作（可选）")
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text("开启辅助功能权限后，可用平板触控操作 Mac。")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Button(action: {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }) {
                            HStack {
                                Image(systemName: "gear")
                                Text("打开设置")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(Color.blue.opacity(0.08))
                    .cornerRadius(8)
                }
            }
        }

        // Performance (when connected)
        if settings.clientConnected {
            FrostedGroupBox(title: "实时性能", icon: "speedometer") {
                HStack {
                    VStack(alignment: .leading) {
                        Text("FPS")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        Text(String(format: "%.1f", settings.currentFPS))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.green)
                    }
                    Spacer()
                    VStack(alignment: .leading) {
                        Text("实时码率")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        Text(String(format: "%.1f Mbps", settings.currentBitrate))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.accentColor)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var displayPane: some View {
        // Resolution
        FrostedGroupBox(title: "分辨率", icon: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 14) {
                // Auto resolution matching toggle
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("自动适配平板最佳分辨率")
                                .font(.system(size: 12, weight: .medium))
                            Text(settings.autoMatchResolution ? "自动" : "手动")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(settings.autoMatchResolution ? .green : .orange)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill((settings.autoMatchResolution ? Color.green : Color.orange).opacity(0.14))
                                )
                        }
                        if settings.autoMatchResolution {
                            if let detected = settings.detectedTabletResolution {
                                Text("已识别平板：\(detected) · 当前自动输出 \(settings.resolution.replacingOccurrences(of: "x", with: " × "))\(settings.hiDPI ? " (HiDPI)" : "")，关闭开关可手动调节。")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text("连上平板后自动识别原生分辨率与解码能力（当前 \(settings.resolution.replacingOccurrences(of: "x", with: " × "))）；关闭开关可手动调节。")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } else {
                            Text(settings.detectedTabletResolution.map { "已识别平板：\($0) · 当前使用下方手动配置" } ?? "已关闭自动适配，请在下方选择分辨率或开启 HiDPI。")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer()
                    Toggle("", isOn: $settings.autoMatchResolution)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.04))
                )

                // Manual Resolution & HiDPI (shown only when auto-match is OFF)
                if !settings.autoMatchResolution {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("手动分辨率（当前：\(settings.resolution.replacingOccurrences(of: "x", with: " × "))）")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Spacer()
                            Toggle("显示全部", isOn: $settings.showAllResolutions)
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                        }

                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                if settings.showAllResolutions {
                                    // Custom (Apply) values aren't in any preset group —
                                    // surface them so the selection is visible in the list.
                                    if !DisplaySettings.allResolutions.contains(settings.resolution) {
                                        HStack(spacing: 6) {
                                            Text("自定义")
                                                .font(.system(size: 11, weight: .semibold))
                                            Text("手动设置")
                                                .font(.system(size: 10))
                                                .foregroundColor(.secondary)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(Color.primary.opacity(0.03))

                                        ResolutionRow(resolution: settings.resolution, isSelected: true) {}
                                    }
                                    ForEach(DisplaySettings.resolutionGroups) { group in
                                        HStack(spacing: 6) {
                                            Text(group.name)
                                                .font(.system(size: 11, weight: .semibold))
                                            Text(group.ratio)
                                                .font(.system(size: 10))
                                                .foregroundColor(.secondary)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(Color.primary.opacity(0.03))

                                        ForEach(group.resolutions, id: \.self) { res in
                                            ResolutionRow(resolution: res, isSelected: settings.resolution == res) {
                                                settings.selectManualResolution(res)
                                            }
                                        }
                                    }
                                } else {
                                    ForEach(DisplaySettings.commonResolutions, id: \.self) { res in
                                        ResolutionRow(resolution: res, isSelected: settings.resolution == res) {
                                            settings.selectManualResolution(res)
                                        }
                                    }
                                    // Current selection from the full list or a custom
                                    // Apply — keep it visible in the compact list too.
                                    if !DisplaySettings.commonResolutions.contains(settings.resolution) {
                                        ResolutionRow(resolution: settings.resolution, isSelected: true) {}
                                    }
                                }
                            }
                        }
                        .frame(height: settings.showAllResolutions ? 180 : 140)
                        .background(.ultraThinMaterial)
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                        )

                        if settings.showAllResolutions {
                            HStack(spacing: 8) {
                                TextField("宽", text: $customWidthText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 70)
                                Text("x")
                                    .foregroundColor(.secondary)
                                TextField("高", text: $customHeightText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 70)
                                Button("应用") {
                                    guard customResolutionValid,
                                          let w = customWidthValue,
                                          let h = customHeightValue else { return }
                                    settings.customWidth = w
                                    settings.customHeight = h
                                    settings.autoMatchResolution = false
                                    settings.applyCustomResolution()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(!customResolutionValid)
                            }
                            .onAppear {
                                customWidthText = String(settings.customWidth)
                                customHeightText = String(settings.customHeight)
                            }
                            if !customResolutionValid {
                                Text("支持范围：640–7680 × 480–4320")
                                    .font(.system(size: 10))
                                    .foregroundColor(.orange)
                            }
                        }
                    }

                    // HiDPI (Retina)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("HiDPI（视网膜缩放）")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Text("以 2× 分辨率渲染使文字更清晰，会增加带宽与功耗。")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.7))
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { settings.hiDPI },
                            set: { newValue in
                                settings.autoMatchResolution = false
                                settings.hiDPI = newValue
                            }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                    }
                }
            }
        }

        // Refresh Rate (own block)
        FrostedGroupBox(title: "刷新率", icon: "speedometer") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("帧率")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(settings.refreshRate) Hz")
                        .font(.system(size: 11, weight: .medium))
                }

                HStack(spacing: 6) {
                    ForEach([30, 60, 90, 120], id: \.self) { rate in
                        BitrateButton(
                            label: "\(rate)",
                            value: rate,
                            currentValue: settings.refreshRate,
                            disabled: false
                        ) {
                            settings.refreshRate = rate
                        }
                    }
                }

                // Custom rate (issue #41): budget tablets can be
                // artifact-free below a preset but not at it —
                // let users find their panel's sweet spot.
                HStack(spacing: 8) {
                    Text("自定义")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    Slider(
                        value: Binding(
                            get: { Double(settings.refreshRate) },
                            set: {
                                let rate = Int($0.rounded())
                                if rate != settings.refreshRate {
                                    settings.refreshRate = rate
                                }
                            }
                        ),
                        in: 15...120,
                        step: 1
                    )
                }

                if settings.refreshRate >= 90 {
                    Text("高刷新率，画面更顺滑")
                        .font(.system(size: 10))
                        .foregroundColor(.green)
                } else if ![30, 60].contains(settings.refreshRate) {
                    Text("自定义帧率 — 可按平板解码上限微调避免花屏")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
            }
        }

        // Streaming Settings
        FrostedGroupBox(title: "推流设置", icon: "antenna.radiowaves.left.and.right") {
            VStack(alignment: .leading, spacing: 16) {
                // Bitrate
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("目标码率")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(settings.effectiveBitrate) Mbps")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(.accentColor)
                    }

                    HStack(spacing: 6) {
                        BitrateButton(label: "40", value: 40, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 40
                        }
                        BitrateButton(label: "80", value: 80, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 80
                        }
                        BitrateButton(label: "150", value: 150, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 150
                        }
                        BitrateButton(label: "300", value: 300, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 300
                        }
                        BitrateButton(label: "1000", value: 1000, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 1000
                        }
                    }

                    HStack(spacing: 8) {
                        Text("20")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                        Slider(value: Binding(
                            get: { Double(settings.bitrate) },
                            set: { settings.bitrate = Int($0) }
                        ), in: 20...5000, step: 10)
                        .disabled(settings.gamingBoost)
                        Text("5000")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }

                    if settings.gamingBoost {
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 10))
                            Text("游戏增强模式下锁定为 1000 Mbps")
                                .font(.system(size: 10))
                        }
                        .foregroundColor(.orange)
                    }
                }

                // Quality
                VStack(alignment: .leading, spacing: 8) {
                    Text("画质预设")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    Picker("", selection: $settings.quality) {
                        Text("极低延迟").tag("ultralow")
                        Text("低").tag("low")
                        Text("中").tag("medium")
                        Text("高").tag("high")
                    }
                    .pickerStyle(.segmented)
                    .disabled(settings.gamingBoost)

                    if settings.gamingBoost {
                        Text("游戏增强模式下画质预设锁定为极低延迟")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                    } else if settings.quality == "ultralow" {
                        Text("编码最快，延迟最低")
                            .font(.system(size: 10))
                            .foregroundColor(.green)
                    }
                }
            }
        }

        // Gaming Boost
        FrostedGroupBox(title: "游戏增强", icon: settings.gamingBoost ? "bolt.fill" : "bolt") {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用游戏模式")
                            .font(.system(size: 12, weight: .medium))
                        Text("针对低延迟高帧率场景优化")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.gamingBoost)
                        .labelsHidden()
                }

                if settings.gamingBoost {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.system(size: 10))
                            Text("高码率（1000 Mbps）")
                                .font(.system(size: 11))
                        }
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.system(size: 10))
                            Text("120 Hz 刷新率")
                                .font(.system(size: 11))
                        }
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.system(size: 10))
                            Text("极低延迟编码")
                                .font(.system(size: 11))
                        }
                    }
                    .padding(.leading, 4)
                    .foregroundColor(.secondary)
                }
            }
        }

        // Orientation & Mirroring (placed at bottom of Display pane)
        FrostedGroupBox(title: "方向", icon: "rotate.right") {
            VStack(alignment: .leading, spacing: 12) {
                // Rotation
                VStack(alignment: .leading, spacing: 8) {
                    Text("画面旋转")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.accentColor.opacity(0.5), lineWidth: 1)
                                .frame(width: 80, height: 50)
                                .scaleEffect(x: settings.flipHorizontal ? -1 : 1, y: settings.flipVertical ? -1 : 1)
                                .rotationEffect(.degrees(Double(settings.rotation)))

                            Text(settings.rotation == 90 || settings.rotation == 270 ? "竖屏" : "横屏")
                                .font(.system(size: 8))
                                .foregroundColor(.secondary)
                        }
                        .frame(width: 100, height: 80)

                        VStack(spacing: 6) {
                            HStack(spacing: 6) {
                                RotationButton(degrees: 270, label: "270°", isSelected: settings.rotation == 270) {
                                    settings.rotation = 270
                                }
                                RotationButton(degrees: 0, label: "0°", isSelected: settings.rotation == 0) {
                                    settings.rotation = 0
                                }
                                RotationButton(degrees: 90, label: "90°", isSelected: settings.rotation == 90) {
                                    settings.rotation = 90
                                }
                            }
                            HStack(spacing: 6) {
                                Spacer()
                                RotationButton(degrees: 180, label: "180°", isSelected: settings.rotation == 180) {
                                    settings.rotation = 180
                                }
                                Spacer()
                            }
                        }
                    }

                    if settings.rotation == 90 || settings.rotation == 270 {
                        Text("显示器将以竖屏方向运行")
                            .font(.system(size: 10))
                            .foregroundColor(.accentColor)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("水平翻转")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Text("左右镜像画面")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.7))
                        }
                        Spacer()
                        Toggle("", isOn: $settings.flipHorizontal)
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("垂直翻转")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Text("上下镜像画面")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.7))
                        }
                        Spacer()
                        Toggle("", isOn: $settings.flipVertical)
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                    }
                }
                .padding(.top, 2)

                HStack {
                    Spacer()
                    Button(action: {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.displays?displayArrangement")!)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "rectangle.connected.to.line.below")
                            Text("排列显示器…")
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    @ViewBuilder
    private var generalPane: some View {
        // Network & Connection (merged from Connection tab)
        FrostedGroupBox(title: "网络与连接", icon: "network") {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(settings.clientConnected ? Color.green : Color.secondary.opacity(0.3))
                            .frame(width: 6, height: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("连接方式")
                                .font(.system(size: 12, weight: .medium))
                            Text(settings.clientConnected
                                 ? "正在向平板推流"
                                 : (settings.isRunning ? "等待平板连接" : "未运行"))
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        ConnectionModePicker(selection: settings.connectionMode) { settings.connectionMode = $0 }
                            .help("选择平板连接方式：USB 有线或局域网 Wi‑Fi")
                    }
                    Text("单台副屏支持 USB 或局域网 Wi‑Fi 连接；切换连接方式会断开当前平板。")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("服务端口")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        TextField("端口", value: $settings.port, format: .number.grouping(.never))
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                            .disabled(settings.isRunning)
                    }

                    if settings.isRunning {
                        Text("请先停止服务再修改端口")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                    } else if settings.connectionMode == .wireless {
                        Text("修改端口后需在平板端重新扫码或输入新端口配对。")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    } else if settings.port != 54321 {
                        Text("已使用自定义端口，Android 端需填写相同端口。")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
            }
        }

        // Wireless-mode-only: QR + Paired Devices.
        if settings.connectionMode == .wireless {
            WirelessSection(settings: settings,
                            pairedDeviceStore: (NSApp.delegate as? AppDelegate)?.pairedDeviceStore ?? PairedDeviceStore())
        }

        // Startup / headless behaviour
        FrostedGroupBox(title: "启动选项", icon: "power") {
            VStack(alignment: .leading, spacing: 12) {
                if #available(macOS 13.0, *) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("登录时自动启动")
                                .font(.system(size: 12, weight: .medium))
                            Text("登录 macOS 后自动在后台运行安航。")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { daemonEnabled },
                            set: { newValue in
                                do {
                                    if newValue {
                                        try DaemonManager.shared.enable()
                                    } else {
                                        try DaemonManager.shared.disable()
                                    }
                                } catch {
                                    print("Daemon toggle failed: \(error)")
                                }
                                daemonEnabled = DaemonManager.shared.isEnabled
                            }
                        ))
                        .labelsHidden()
                    }
                    Divider()
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启动应用时自动开启服务")
                            .font(.system(size: 12, weight: .medium))
                        Text("打开应用后自动监听端口，平板可直接连接。")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.autoStartStreamingOnLaunch)
                        .labelsHidden()
                }

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("自动启动模式")
                            .font(.system(size: 12, weight: .medium))
                        Text("自动开启服务时默认使用的连接方式。")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Picker("", selection: $settings.startupMode) {
                        Text("USB").tag(ConnectionMode.usb)
                        Text("无线局域网").tag(ConnectionMode.wireless)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 170)
                    .disabled(!settings.autoStartStreamingOnLaunch)
                }
            }
        }
        .onAppear {
            if #available(macOS 13.0, *) {
                daemonEnabled = DaemonManager.shared.isEnabled
            }
        }

        // Touch Control
        FrostedGroupBox(title: "触控操作", icon: "hand.tap") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用触控输入")
                            .font(.system(size: 12, weight: .medium))
                        Text("允许通过平板触控操作 Mac")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.touchEnabled)
                        .labelsHidden()
                }

                if !settings.touchEnabled {
                    Text("已关闭触控输入 — 平板当前为仅观看模式")
                        .font(.system(size: 10))
                        .foregroundColor(.orange)
                }
            }
        }

        FrostedGroupBox(title: "恢复默认", icon: "arrow.counterclockwise") {
            appActionRow(title: "重置所有设置",
                         detail: "将分辨率、端口与偏好恢复为默认值（重启与退出已移至顶部「安航」菜单栏）。",
                         button: "重置…",
                         role: .destructive) {
                showResetConfirmation = true
            }
        }
        .alert("重置设置", isPresented: $showResetConfirmation) {
            Button("取消", role: .cancel) { }
            Button("重置", role: .destructive) {
                settings.resetToDefaults()
                if let window = NSApp.windows.first(where: { $0.title == AppInfo.displayName }) {
                    window.center()
                }
            }
        } message: {
            Text("确定要将所有设置恢复为默认值吗？")
        }
    }

    // MARK: - Shared pieces

    private func appActionRow(title: String, detail: String, button: String, role: ButtonRole? = nil, action: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button(button, role: role, action: action)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
    }
}

// MARK: - Supporting Views

/// Compact top-right Start/Stop status button: icon + semantic color + hover tooltip.
struct ServerStatusHeaderButton: View {
    @ObservedObject var settings: DisplaySettings
    @State private var hovering = false

    private var tooltipText: String {
        if !settings.hasScreenRecordingPermission {
            return "请先授予屏幕录制权限后再启动服务"
        }
        if settings.isRunning {
            let state = settings.clientConnected ? "已连接平板" : "等待连接"
            return "服务运行中（\(state) · 端口 \(settings.port)）· 点击停止服务"
        }
        return "服务已停止 · 点击启动服务"
    }

    private var iconColor: Color {
        if !settings.hasScreenRecordingPermission {
            return .orange.opacity(0.8)
        }
        return settings.isRunning ? .green : (hovering ? .accentColor : .secondary)
    }

    private var fillColor: Color {
        if !settings.hasScreenRecordingPermission {
            return .orange.opacity(0.10)
        }
        if settings.isRunning {
            return .green.opacity(hovering ? 0.26 : 0.16)
        }
        return Color.primary.opacity(hovering ? 0.12 : 0.06)
    }

    private var strokeColor: Color {
        if !settings.hasScreenRecordingPermission {
            return .orange.opacity(0.30)
        }
        if settings.isRunning {
            return .green.opacity(0.45)
        }
        return Color.primary.opacity(hovering ? 0.24 : 0.12)
    }

    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                settings.toggleServer()
            }
        }) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "power")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(iconColor)
                    .frame(width: 34, height: 34)
                    .background {
                        Circle()
                            .fill(fillColor)
                            .overlay {
                                Circle()
                                    .strokeBorder(strokeColor, lineWidth: 1)
                            }
                    }

                if settings.isRunning {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                        .overlay {
                            Circle()
                                .stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 1.5)
                        }
                        .offset(x: 1, y: -1)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!settings.hasScreenRecordingPermission)
        .opacity(settings.hasScreenRecordingPermission ? 1.0 : 0.7)
        .scaleEffect(hovering && settings.hasScreenRecordingPermission ? 1.06 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: hovering)
        .onHover { hovering = $0 }
        .help(tooltipText)
    }
}

/// The small "LAN" mark next to the app name.
struct LanBadge: View {
    var body: some View {
        Text("LAN")
            .font(.system(size: 9, weight: .heavy, design: .rounded))
            .foregroundColor(.green)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.green.opacity(0.14))
            }
            .fixedSize()
    }
}

/// USB | Wi‑Fi for the display. The highlight slides between the two.
struct ConnectionModePicker: View {
    let selection: ConnectionMode
    let onSelect: (ConnectionMode) -> Void
    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ConnectionMode.allCases, id: \.self) { mode in
                Button(action: { if mode != selection { onSelect(mode) } }) {
                    Text(mode == .usb ? "USB" : "Wi‑Fi")
                        .font(.system(size: 10, weight: selection == mode ? .semibold : .regular))
                        .padding(.horizontal, 9)
                        .frame(height: 20)
                        .background {
                            if selection == mode {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color(nsColor: .controlColor))
                                    .shadow(color: Color.black.opacity(0.18), radius: 1, y: 0.5)
                                    .matchedGeometryEffect(id: "highlight", in: highlight)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.08))
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: selection)
        .fixedSize()
    }
}

/// The classic three diagonal lines in the window's bottom-right corner.
struct ResizeGrip: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            for offset in stride(from: 3, through: w - 1, by: 4) {
                var path = Path()
                path.move(to: CGPoint(x: w, y: w - offset))
                path.addLine(to: CGPoint(x: w - offset, y: w))
                context.stroke(path, with: .color(.secondary.opacity(0.35)), lineWidth: 1)
            }
        }
        .frame(width: 12, height: 12)
        .help("拖动调整窗口大小")
    }
}

/// One row of the settings sidebar.
struct SidebarItem: View {
    let pane: SettingsPane
    let isSelected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: pane.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .accentColor)
                    .frame(width: 20)
                Text(pane.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .foregroundColor(isSelected ? .white : .primary)
            .background(isSelected ? Color.accentColor : Color.primary.opacity(hovering ? 0.06 : 0))
            .cornerRadius(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Pure-offline About page: version, LAN-only guarantee, manual update info, MIT attribution.
struct AboutContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .shadow(color: Color.black.opacity(0.25), radius: 8, y: 4)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Text(AppInfo.displayName)
                                .font(.system(size: 19, weight: .bold, design: .rounded))
                            LanBadge()
                        }
                        Text("英文名称：\(AppInfo.englishName)")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.primary.opacity(0.85))
                        HStack(spacing: 6) {
                            Text("作者：")
                                .foregroundColor(.secondary)
                            Link(AppInfo.authorName, destination: AppInfo.authorURL)
                                .font(.system(size: 11.5, weight: .medium))
                            Text("· 版本 \(AppInfo.version) · \(AppInfo.bundleIdentifier)")
                                .foregroundColor(.secondary)
                        }
                        .font(.system(size: 11.5))
                    }
                    Spacer()
                }

                Divider()

                Text("将 Android 平板或手机变为 Mac 的独立副屏，支持 USB 有线与纯局域网 Wi‑Fi 连接。")
                    .font(.system(size: 12.5))
                    .foregroundColor(.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frostedCard()

            // Voluntary Sponsorship Card (local offline QR PNGs, zero network)
            FrostedGroupBox(title: "支持作者 · 请喝杯咖啡", icon: "heart.fill") {
                VStack(alignment: .leading, spacing: 14) {
                    Text("「安航」由 \(AppInfo.authorName) 个人汉化与长期维护，所有功能均已免费开放。如果它帮你的闲置平板重获新生，欢迎自愿扫码打赏支持 ☕")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 16) {
                        donateQRCard(
                            imageName: "wechat",
                            title: "微信赞赏",
                            accentColor: Color(red: 0.03, green: 0.76, blue: 0.38)
                        )
                        donateQRCard(
                            imageName: "alipay",
                            title: "支付宝打赏",
                            accentColor: Color(red: 0.09, green: 0.47, blue: 1.0)
                        )
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            FrostedGroupBox(title: "三无承诺与纯局域网安全", icon: "lock.shield") {
                VStack(alignment: .leading, spacing: 14) {
                    aboutFeatureRow(
                        icon: "checkmark.shield.fill",
                        color: .green,
                        title: "无广告 · 无收费 · 无限制",
                        detail: "完全开源免费（MIT），无账号、无 Pro 分级与功能锁，所有能力全部开放。"
                    )

                    Divider().opacity(0.45)

                    aboutFeatureRow(
                        icon: "wifi.slash",
                        color: .blue,
                        title: "零外网访问",
                        detail: "不内置自动更新、不含遥测统计，应用进程不会主动发起任何外网连接。"
                    )

                    Divider().opacity(0.45)

                    aboutFeatureRow(
                        icon: "network.badge.shield.half.filled",
                        color: .cyan,
                        title: "防外网识别",
                        detail: "仅放行 RFC 1918 私有局域网 IP 与 USB 回环，静默拒绝 VPN 与公网来源。"
                    )

                    Divider().opacity(0.45)

                    HStack(alignment: .top, spacing: 11) {
                        aboutIconBadge(icon: "arrow.down.circle.fill", color: .teal)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("手动更新")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.primary)
                            Text("如需新版本，可点击下方链接在浏览器中手动访问 GitHub Releases 下载：")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                            Link(destination: AppInfo.githubReleasesURL) {
                                HStack(spacing: 4) {
                                    Text(AppInfo.githubReleasesText)
                                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    Image(systemName: "arrow.up.right.square")
                                        .font(.system(size: 11))
                                }
                            }
                            .padding(.top, 1)
                        }
                    }

                    Divider().opacity(0.45)

                    HStack(alignment: .top, spacing: 11) {
                        aboutIconBadge(icon: "chevron.left.forwardslash.chevron.right", color: .purple)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("开源致谢")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.primary)
                            HStack(spacing: 4) {
                                Text("基于")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                                Link(destination: AppInfo.upstreamProjectURL) {
                                    HStack(spacing: 3) {
                                        Text(AppInfo.upstreamProjectName)
                                            .font(.system(size: 12, weight: .medium))
                                        Image(systemName: "arrow.up.right")
                                            .font(.system(size: 9.5, weight: .semibold))
                                    }
                                }
                                Text("(MIT) 二次开发")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    @ViewBuilder
    private func donateQRCard(imageName: String, title: String, accentColor: Color) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                Circle()
                    .fill(accentColor)
                    .frame(width: 7, height: 7)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.primary)
            }

            if let nsImage = AppInfo.donateQRImage(named: imageName) {
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(width: 158, height: 158)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(accentColor.opacity(0.35), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.18), radius: 6, y: 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
    }

    private func aboutIconBadge(icon: String, color: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(color)
            .frame(width: 28, height: 28)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(color.opacity(0.14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(color.opacity(0.28), lineWidth: 1)
                    }
            }
    }

    private func aboutFeatureRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            aboutIconBadge(icon: icon, color: color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension View {
    /// The FrostedGroupBox surface without a title row.
    func frostedCard() -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.ultraThinMaterial)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            }
    }
}

struct StatusRow: View {
    let title: String
    let status: String
    let color: Color
    var hint: String?
    @State private var showHint = false
    @State private var hovering = false

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
            if let hint = hint {
                Button(action: { showHint.toggle() }) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 11))
                        .foregroundColor(hovering ? .accentColor : .secondary)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .help(hint)
                .popover(isPresented: $showHint, arrowEdge: .top) {
                    Text(hint)
                        .font(.system(size: 12))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 280, alignment: .leading)
                        .padding(12)
                }
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                Text(status)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(color)
            }
        }
    }
}

struct ResolutionRow: View {
    let resolution: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(resolution.replacingOccurrences(of: "x", with: " x "))
                    .font(.system(size: 12))
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(isSelected ? Color.accentColor : (isHovered ? Color.primary.opacity(0.05) : Color.clear))
            .foregroundColor(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

struct BitrateButton: View {
    let label: String
    let value: Int
    let currentValue: Int
    let disabled: Bool
    let action: () -> Void
    @State private var isHovered = false

    var isSelected: Bool { currentValue == value }

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.accentColor)
                    } else {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                            }
                    }
                }
                .foregroundColor(isSelected ? .white : (disabled ? .secondary : .primary))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1)
        .onHover { isHovered = $0 }
    }
}

struct RotationButton: View {
    let degrees: Int
    let label: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 2)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.5), lineWidth: 1)
                    .frame(width: degrees == 90 || degrees == 270 ? 16 : 24, height: degrees == 90 || degrees == 270 ? 24 : 16)

                Text("\(label)")
                    .font(.system(size: 9))
                    .foregroundColor(isSelected ? .accentColor : .secondary)
            }
            .frame(width: 50, height: 40)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.accentColor.opacity(0.15))
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.accentColor, lineWidth: 1)
                        }
                } else {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                        }
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Display Settings

class DisplaySettings: ObservableObject {
    private let defaults = UserDefaults.standard
    private let keyPrefix = "DroidCar_"

    @Published var autoMatchResolution: Bool {
        didSet { save("autoMatchResolution", autoMatchResolution) }
    }
    @Published var resolution: String {
        didSet { save("resolution", resolution) }
    }
    @Published var refreshRate: Int {
        didSet { save("refreshRate", refreshRate) }
    }
    @Published var hiDPI: Bool {
        didSet { save("hiDPI", hiDPI) }
    }
    @Published var bitrate: Int {
        didSet { save("bitrate", bitrate) }
    }
    @Published var quality: String {
        didSet { save("quality", quality) }
    }
    @Published var gamingBoost: Bool {
        didSet { save("gamingBoost", gamingBoost) }
    }
    @Published var port: UInt16 {
        didSet { save("port", Int(port)) }
    }
    @Published var rotation: Int {
        didSet { save("rotation", rotation) }
    }
    @Published var flipHorizontal: Bool {
        didSet { save("flipHorizontal", flipHorizontal) }
    }
    @Published var flipVertical: Bool {
        didSet { save("flipVertical", flipVertical) }
    }
    @Published var showAllResolutions: Bool {
        didSet { save("showAllResolutions", showAllResolutions) }
    }
    @Published var customWidth: Int {
        didSet { save("customWidth", customWidth) }
    }
    @Published var customHeight: Int {
        didSet { save("customHeight", customHeight) }
    }
    @Published var touchEnabled: Bool {
        didSet { save("touchEnabled", touchEnabled) }
    }
    @Published var connectionMode: ConnectionMode {
        didSet { save("connectionMode", connectionMode.rawValue) }
    }
    @Published var autoStartStreamingOnLaunch: Bool {
        didSet { save("autoStartStreamingOnLaunch", autoStartStreamingOnLaunch) }
    }
    @Published var startupMode: ConnectionMode {
        didSet { save("startupMode", startupMode.rawValue) }
    }

    // Runtime state (not persisted)
    @Published var selectedPane: SettingsPane = .overview
    @Published var displayCreated = false
    @Published var clientConnected = false
    /// Physical/sustainable resolution reported by the connected tablet (e.g. "1920 × 1200").
    @Published var detectedTabletResolution: String?
    /// Device name of the wireless client currently streaming (nil when none).
    /// WirelessSection reads this to show a "Connected" badge on the matching row.
    @Published var currentWirelessDevice: String?
    /// One-time wireless pairing code (issue #35). Non-nil only while the
    /// server is running in wireless mode; never persisted.
    @Published var pairingCode: String?
    @Published var hasScreenRecordingPermission = false
    @Published var hasAccessibilityPermission = false
    /// Mirrors `NSScreen.screensHaveSeparateSpaces`. When the user has turned
    /// off "Displays have separate Spaces", macOS blanks every other display
    /// (including our virtual one) whenever any app goes fullscreen — the
    /// tablet shows black while the stream keeps flowing (issue #50). The
    /// setting only takes effect after logout, so this is a per-session fact.
    @Published var displaysHaveSeparateSpaces = true
    @Published var adbInstalled = false
    @Published var adbReverseConfigured = false
    @Published var usbDeviceConnected = false
    @Published var wifiConnected = false
    @Published var listeningAddress: String?
    @Published var isRunning = false
    @Published var currentFPS: Double = 0
    @Published var currentBitrate: Double = 0
    @Published var captureMethod: String = "初始化中..."

    var onToggleServer: (() -> Void)?

    init() {
        self.autoMatchResolution = defaults.object(forKey: keyPrefix + "autoMatchResolution") as? Bool ?? true
        self.resolution = defaults.string(forKey: keyPrefix + "resolution") ?? "1920x1200"
        self.refreshRate = defaults.object(forKey: keyPrefix + "refreshRate") as? Int ?? 60  // Default: 60 — balanced for most tablets. 120 may saturate high-res panel pipelines.
        self.hiDPI = defaults.bool(forKey: keyPrefix + "hiDPI")
        self.bitrate = defaults.object(forKey: keyPrefix + "bitrate") as? Int ?? 80  // Default: 80 Mbps (crisp H.265 with low burst power)
        self.quality = defaults.string(forKey: keyPrefix + "quality") ?? "ultralow"  // Default: fastest encoding
        self.gamingBoost = defaults.bool(forKey: keyPrefix + "gamingBoost")
        // Default port 54321 (was 8888 in <=0.7.1; 8888 collides with jupyter/splunk/HP printers).
        // Existing users keep their saved value.
        self.port = UInt16(defaults.object(forKey: keyPrefix + "port") as? Int ?? 54321)
        self.rotation = defaults.object(forKey: keyPrefix + "rotation") as? Int ?? 0
        self.flipHorizontal = defaults.bool(forKey: keyPrefix + "flipHorizontal")
        self.flipVertical = defaults.bool(forKey: keyPrefix + "flipVertical")
        self.showAllResolutions = defaults.bool(forKey: keyPrefix + "showAllResolutions")
        self.customWidth = defaults.object(forKey: keyPrefix + "customWidth") as? Int ?? 1920
        self.customHeight = defaults.object(forKey: keyPrefix + "customHeight") as? Int ?? 1200
        self.touchEnabled = defaults.object(forKey: keyPrefix + "touchEnabled") as? Bool ?? true
        let modeRaw = defaults.string(forKey: keyPrefix + "connectionMode") ?? ConnectionMode.usb.rawValue
        self.connectionMode = ConnectionMode(rawValue: modeRaw) ?? .usb
        self.autoStartStreamingOnLaunch = defaults.object(forKey: keyPrefix + "autoStartStreamingOnLaunch") as? Bool ?? false
        let startupRaw = defaults.string(forKey: keyPrefix + "startupMode") ?? modeRaw
        self.startupMode = ConnectionMode(rawValue: startupRaw) ?? .usb

        print("Loaded settings: \(resolution) @ \(refreshRate)Hz, bitrate=\(bitrate), quality=\(quality)")
    }

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: keyPrefix + key)
    }

    /// The tablet-specific slice of the settings, plus the display position
    /// VirtualDisplayManager last saved (same `SideScreen_` keys).
    var profileSettings: ProfileSettings {
        let hasPosition = defaults.bool(forKey: keyPrefix + "hasPosition")
        return ProfileSettings(
            resolution: resolution,
            refreshRate: refreshRate,
            hiDPI: hiDPI,
            rotation: rotation,
            flipHorizontal: flipHorizontal,
            flipVertical: flipVertical,
            bitrate: bitrate,
            quality: quality,
            gamingBoost: gamingBoost,
            touchEnabled: touchEnabled,
            autoMatchResolution: autoMatchResolution,
            positionX: hasPosition ? defaults.integer(forKey: keyPrefix + "positionX") : nil,
            positionY: hasPosition ? defaults.integer(forKey: keyPrefix + "positionY") : nil
        )
    }

    /// Make `profile` the current settings. Only changed values are assigned,
    /// so observers fire just for what actually differs.
    func apply(_ profile: ProfileSettings) {
        if autoMatchResolution != profile.autoMatchResolution { autoMatchResolution = profile.autoMatchResolution }
        if resolution != profile.resolution { resolution = profile.resolution }
        if refreshRate != profile.refreshRate { refreshRate = profile.refreshRate }
        if hiDPI != profile.hiDPI { hiDPI = profile.hiDPI }
        if rotation != profile.rotation { rotation = profile.rotation }
        if flipHorizontal != profile.flipHorizontal { flipHorizontal = profile.flipHorizontal }
        if flipVertical != profile.flipVertical { flipVertical = profile.flipVertical }
        if bitrate != profile.bitrate { bitrate = profile.bitrate }
        if quality != profile.quality { quality = profile.quality }
        if gamingBoost != profile.gamingBoost { gamingBoost = profile.gamingBoost }
        if touchEnabled != profile.touchEnabled { touchEnabled = profile.touchEnabled }
        if let x = profile.positionX, let y = profile.positionY {
            save("positionX", x)
            save("positionY", y)
            save("hasPosition", true)
        } else {
            defaults.removeObject(forKey: keyPrefix + "hasPosition")
        }
    }

    struct ResolutionGroup: Identifiable {
        let id = UUID()
        let name: String
        let ratio: String
        let resolutions: [String]
    }

    static let resolutionGroups: [ResolutionGroup] = [
        ResolutionGroup(name: "16:10", ratio: "宽屏", resolutions: [
            "1280x800", "1440x900", "1680x1050", "1920x1200", "2304x1440", "2560x1600"
        ]),
        ResolutionGroup(name: "16:9", ratio: "高清/4K", resolutions: [
            "1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440", "3840x2160"
        ]),
        ResolutionGroup(name: "4:3", ratio: "经典", resolutions: [
            "1024x768", "1280x960", "1600x1200"
        ]),
        ResolutionGroup(name: "3:2", ratio: "Surface/Pixel", resolutions: [
            "1920x1280", "2160x1440", "2736x1824"
        ]),
        ResolutionGroup(name: "5:3", ratio: "宽屏平板", resolutions: [
            "2000x1200", "2560x1536", "2800x1680"
        ]),
        ResolutionGroup(name: "4:3", ratio: "iPad", resolutions: [
            "2048x1536", "2224x1668", "2388x1668", "2732x2048"
        ])
    ]

    static let commonResolutions = [
        "1920x1080", "1920x1200", "2560x1440", "2560x1600"
    ]

    static var allResolutions: [String] {
        resolutionGroups.flatMap { $0.resolutions }
    }

    var effectiveBitrate: Int {
        return gamingBoost ? 1000 : bitrate
    }

    var effectiveQuality: String {
        return gamingBoost ? "ultralow" : quality
    }

    var effectiveRefreshRate: Int {
        return gamingBoost ? 120 : refreshRate
    }

    func selectManualResolution(_ res: String) {
        autoMatchResolution = false
        resolution = res
    }

    func toggleServer() {
        onToggleServer?()
    }

    func resetToDefaults() {
        let keys = ["autoMatchResolution", "resolution", "refreshRate", "hiDPI", "bitrate", "quality",
                    "gamingBoost", "port", "rotation", "flipHorizontal", "flipVertical", "showAllResolutions",
                    "customWidth", "customHeight", "touchEnabled", "autoStartStreamingOnLaunch", "startupMode"]
        for key in keys {
            defaults.removeObject(forKey: keyPrefix + key)
        }

        autoMatchResolution = true
        resolution = "1920x1200"
        refreshRate = 60  // Default: balanced 60 Hz
        hiDPI = false
        bitrate = 80  // Default: 80 Mbps
        quality = "ultralow"  // Default: fastest encoding
        gamingBoost = false
        port = 54321
        rotation = 0
        flipHorizontal = false
        flipVertical = false
        showAllResolutions = false
        customWidth = 1920
        customHeight = 1200
        touchEnabled = true
        autoStartStreamingOnLaunch = false
        startupMode = .usb

        print("Settings reset to defaults")
    }

    var resolutionSize: (width: Int, height: Int) {
        let parts = resolution.split(separator: "x")
        let baseWidth = Int(parts[0]) ?? 1920
        let baseHeight = Int(parts[1]) ?? 1200
        if rotation == 90 || rotation == 270 {
            return (baseHeight, baseWidth)
        }
        return (baseWidth, baseHeight)
    }

    static func isValidCustomResolution(width: Int, height: Int) -> Bool {
        width >= 640 && width <= 7680 && height >= 480 && height <= 4320
    }

    func applyCustomResolution() {
        if DisplaySettings.isValidCustomResolution(width: customWidth, height: customHeight) {
            resolution = "\(customWidth)x\(customHeight)"
        }
    }
}

// MARK: - Window Controller

class SettingsWindowController: NSWindowController, NSWindowDelegate {
    convenience init(settings: DisplaySettings) {
        let window = ConstrainedWindow(
            contentRect: NSRect(origin: .zero, size: SettingsView.windowSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = AppInfo.displayName
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .windowBackgroundColor
        window.isMovableByWindowBackground = true
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView(settings: settings))
        // Resizable within limits; the size is remembered between launches.
        window.contentMinSize = SettingsView.minWindowSize
        window.contentMaxSize = SettingsView.maxWindowSize
        window.setFrameAutosaveName("DroidCarSettingsWindow")
        window.isReleasedWhenClosed = false

        self.init(window: window)
        window.delegate = self
    }

    func windowDidMove(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let screen = window.screen ?? NSScreen.main else { return }

        var frame = window.frame
        let visibleFrame = screen.visibleFrame
        let minVisibleWidth: CGFloat = 100
        let minVisibleHeight: CGFloat = 50

        if frame.maxX < visibleFrame.minX + minVisibleWidth {
            frame.origin.x = visibleFrame.minX - frame.width + minVisibleWidth
        } else if frame.minX > visibleFrame.maxX - minVisibleWidth {
            frame.origin.x = visibleFrame.maxX - minVisibleWidth
        }

        if frame.maxY < visibleFrame.minY + minVisibleHeight {
            frame.origin.y = visibleFrame.minY - frame.height + minVisibleHeight
        } else if frame.minY > visibleFrame.maxY - minVisibleHeight {
            frame.origin.y = visibleFrame.maxY - minVisibleHeight
        }

        if window.frame != frame {
            window.setFrame(frame, display: true)
        }
    }
}

class ConstrainedWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        guard let screen = screen ?? self.screen ?? NSScreen.main else {
            return frameRect
        }

        var constrainedRect = frameRect
        let visibleFrame = screen.visibleFrame
        let minVisibleWidth: CGFloat = 100
        let minVisibleHeight: CGFloat = 50

        if constrainedRect.maxX < visibleFrame.minX + minVisibleWidth {
            constrainedRect.origin.x = visibleFrame.minX - constrainedRect.width + minVisibleWidth
        } else if constrainedRect.minX > visibleFrame.maxX - minVisibleWidth {
            constrainedRect.origin.x = visibleFrame.maxX - minVisibleWidth
        }

        if constrainedRect.maxY < visibleFrame.minY + minVisibleHeight {
            constrainedRect.origin.y = visibleFrame.minY - constrainedRect.height + minVisibleHeight
        } else if constrainedRect.minY > visibleFrame.maxY - minVisibleHeight {
            constrainedRect.origin.y = visibleFrame.maxY - minVisibleHeight
        }

        return constrainedRect
    }
}

// MARK: - Wireless Section

struct WirelessSection: View {
    @ObservedObject var settings: DisplaySettings
    let pairedDeviceStore: PairedDeviceStore
    @State private var qrImage: NSImage?
    /// What the QR on screen encodes, so it is only redrawn when that changes.
    @State private var qrURL = ""
    @State private var pairedDevices: [PairedDevice] = []
    @State private var showResetConfirm = false
    /// Used to force the relative-time labels to recompute every tick even when
    /// the underlying lastConnected timestamp hasn't changed.
    @State private var nowTick: Date = Date()

    var body: some View {
        VStack(spacing: 12) {
            if !settings.isRunning {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("请先点击左下角「启动服务」开始监听，再扫码或输入配对码。")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(8)
                .background(Color.orange.opacity(0.12))
                .cornerRadius(6)
            }
            FrostedGroupBox(title: "配对设备（纯局域网）", icon: "qrcode") {
                VStack(spacing: 8) {
                    if let qr = qrImage {
                        Image(nsImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 216, height: 216)
                            .padding(16)
                            .background(Color.white)
                            .cornerRadius(10)
                    } else {
                        Text("正在生成二维码…").foregroundColor(.secondary)
                    }
                    Text("使用 Android 端「安航」（无线标签页）扫描此二维码")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    // String(port): interpolated straight into a Text, the number
                    // is formatted for the locale and reads "54,321".
                    Text(LANAddressResolver.primaryIPv4().map { "局域网监听：\($0):" + String(settings.port) } ?? "未检测到私有局域网 IP — 请连接局域网")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                    if let code = settings.pairingCode {
                        HStack(spacing: 10) {
                            VStack { Divider() }
                            Text("无摄像头或手输配对？")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .fixedSize()
                            VStack { Divider() }
                        }
                        .padding(.top, 8)
                        Text(PairingCode.display(code))
                            .font(.system(size: 28, weight: .bold, design: .monospaced))
                            .kerning(3)
                            .textSelection(.enabled)
                        Text("在 Android 端输入上方局域网地址、端口与 8 位一次性配对码。\n每次配对成功后会自动刷新。")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
            }

            FrostedGroupBox(
                title: "已配对设备（\(pairedDevices.count)）",
                icon: "ipad.and.iphone",
                content: {
                if pairedDevices.isEmpty {
                    Text("暂无已配对设备。")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: 6) {
                        ForEach(pairedDevices, id: \.name) { device in
                            let isLive = settings.currentWirelessDevice == device.name
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(device.name).font(.system(size: 12, weight: .medium))
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(isLive ? Color.green : Color.secondary)
                                            .frame(width: 6, height: 6)
                                        Text(isLive ? "已连接" : relativeTimeString(from: device.lastConnected, to: nowTick))
                                            .font(.system(size: 10))
                                            .foregroundColor(isLive ? .green : .secondary)
                                    }
                                }
                                Spacer()
                                Button("移除") {
                                    pairedDeviceStore.forget(name: device.name)
                                    refreshPaired()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            .padding(6)
                            .background(.ultraThinMaterial)
                            .cornerRadius(6)
                        }
                    }
                }
                Button("重置配对令牌（清除全部设备）") {
                    showResetConfirm = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .foregroundColor(.red)
                .padding(.top, 6)
            },
            trailing: {
                Button(action: {
                    nowTick = Date()
                    refreshPaired()
                }) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.borderless)
                .help("刷新设备列表与连接时间")
            })
        }
        .onAppear {
            refreshQR()
            refreshPaired()
            nowTick = Date()
        }
        // One-parameter onChange(of:perform:) works on macOS 13+.
        .onChange(of: settings.port) { _ in refreshQR() }
        .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { now in
            nowTick = now
            refreshPaired()
            refreshQR()
        }
        .alert("确认重置配对令牌？", isPresented: $showResetConfirm) {
            Button("取消", role: .cancel) { }
            Button("重置", role: .destructive) {
                _ = WirelessAuth.reset()
                pairedDeviceStore.clear()
                refreshQR()
                refreshPaired()
            }
        } message: {
            Text("将断开并清除所有已配对设备，需重新扫码或输入新配对码才能连接。")
        }
    }

    private func refreshQR() {
        let token = WirelessAuth.loadOrCreate()
        let interfaces = LANAddressResolver.ipv4Interfaces()
        let host = LANAddressResolver.primary(in: interfaces) ?? "0.0.0.0"
        let name = Host.current().localizedName ?? "Mac"
        let url = PairingURL.build(host: host, port: settings.port, token: token, name: name, altHosts: [])
        guard url != qrURL || qrImage == nil else { return }
        qrURL = url
        qrImage = QRRenderer.render(url: url, size: 216)
    }

    private func refreshPaired() {
        pairedDevices = pairedDeviceStore.all()
    }

    private func relativeTimeString(from past: Date, to now: Date) -> String {
        let elapsed = max(0, now.timeIntervalSince(past))
        if elapsed < 30 { return "刚刚" }
        if elapsed < 60 { return "\(Int(elapsed)) 秒前" }
        if elapsed < 3600 {
            let m = Int(elapsed / 60)
            return "\(m) 分钟前"
        }
        if elapsed < 86400 {
            let h = Int(elapsed / 3600)
            return "\(h) 小时前"
        }
        let d = Int(elapsed / 86400)
        return "\(d) 天前"
    }
}
