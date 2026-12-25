<div align="center">
  <img src="resources/logo/droidcar-icon.png" alt="安航 DroidCar" width="112"/>
  <h1>安航 (DroidCar)</h1>
  <p><strong>安卓版随航</strong> — 将 Android 平板或手机变为 macOS 的纯局域网独立副屏</p>
</div>

---

## 三无保证

- **无广告**：无开屏/横幅广告、无评分弹窗、无推广内容、无任何广告或统计 SDK。
- **无收费**：软件完全免费、源码按 MIT 协议开放；更新全部通过 GitHub Releases 手动下载。
- **无限制**：无账号、无登录、无 Pro/VIP 分级或付费功能锁，所有已实现能力全部开放。

---

## 核心特性

- **全中文界面**：Mac 主机端与 Android 接收端均已完成汉化（通用技术参数如 `FPS`、`Mbps`、`HiDPI`、`USB`、`Wi-Fi` 保持直觉表达）。
- **严格纯局域网，零外网访问 / 零外网暴露**：
  - **无外网通信**：彻底移除 Sparkle 自动更新、Google Play 更新/评分、Google ML Kit 遥测组件及应用内外链跳转；移除 Mac 端 `1.1.1.1` 公网探测；Android 端所有连接直接由数字构造 IPv4，绝不发外部 DNS 请求。
  - **防外网识别与跨网暴露**：Mac 端仅放行 **RFC 1918 私有局域网 IPv4**（`10.0.0.0/8`、`172.16.0.0/12`、`192.168.0.0/16`）与 USB 回环（`127.0.0.1`），静默丢弃 VPN 隧道（`utun`/`ipsec`/`ppp`/`tun`/`tap`）及公网来源，不返回任何协议字节。
  - **无外网离线直连**：Android 端移除 `NET_CAPABILITY_INTERNET` 路由限制，平板连接无互联网的纯内网 Wi-Fi 也可完成扫码/输码配对、显示与重连。
  - **纯离线开源扫码**：使用 CameraX + 开源 [ZXing](https://github.com/zxing/zxing) 替换 Google ML Kit，零 Google 服务依赖。
- **独立应用标识**：包名 / Bundle ID 为 `com.zhangsl.droidcar`，配置独立存储，互不干扰。
- **手动更新**：软件内部绝不联网检查更新，如需新版本请通过浏览器手动访问 [GitHub Releases](https://github.com/SymbolLong/DroidCar/releases) 下载安装。

---

## 系统要求

| | macOS 主机端 | Android 接收端 |
|---|---|---|
| **系统版本** | macOS 13 (Ventura) 及以上 | Android 8.0 (API 26) 及以上 |
| **硬件架构** | Apple Silicon / Intel（通用包） | 支持 H.265 或 H.264 硬件解码 |
| **无线局域网** | 与平板处于同一私有局域网（无需外网） | 无需外网，支持扫码或手动输入 8 位配对码 |
| **USB 有线** | 已安装 `adb`（`brew install --cask android-platform-tools`） | 开启开发者选项与 USB 调试 |

---

## 快速使用（纯局域网无外网模式）

1. 在 Mac 上打开 **安航（DroidCar.app）**，首次按提示授予「屏幕录制」权限（如需平板触控，再按需授予「辅助功能」权限）。
2. 在「显示」页将连接方式切为 **Wi-Fi**，点击左下角 **启动服务**。
3. 在 Android 平板上打开 **安航**，切至 **无线局域网** 标签页：
   - 点击 **扫描二维码** 对准 Mac「连接」页二维码；或
   - 点击 **手动输入局域网 IP 与配对码**，填入 Mac 显示的局域网 IP、端口和 8 位一次性配对码。
4. 配对成功后即可在「系统设置 → 显示器」中拖动排列副屏位置。

> macOS 首次打开自签名应用如遇系统拦截，请在终端执行：`xattr -cr /Applications/DroidCar.app`

---

## Android 双指缩放

连接后，在要放大的按钮附近用两指向外展开，可放大至 4 倍。两指一起拖动画面可查看其他区域，向内捏合可缩小。放大时按一次 Android 返回键还原全屏。断开连接或窗口尺寸变化也会还原。

单指继续操作 Mac。触点按当前缩放和偏移换算，需在 Mac 端允许辅助功能并开启触控。双指缩放本身不需要 Mac 触控权限。

双指缩放默认开启，无需设置。拖动时手机立即显示本地预览，松手约 150 毫秒后请求高清画面。Mac 有额外渲染像素时，会按可见区域重新采集并传输。再次拖动立即回到预览。旧版本、硬件资源不足或网络拥堵时可继续使用本地缩放。

例如，自动适配 2400 × 1080 手机时，支持高清缩放的两端可用 4800 × 2160 像素渲染同样大小的桌面。放大 2 倍时，可见区域刚好有 2400 × 1080 像素。超过 2 倍仍会有插值，阅读小字建议先试 2 倍。高密度渲染会增加 Mac 显存和 GPU 占用，放大时还需要额外一路视频编解码。

连接页右上角的「使用指引」第三步可随时查看操作说明。

## 本地构建

```bash
# 1. 构建 Mac 端（零第三方远程依赖，可纯离线编译）
./scripts/build_mac.sh
# 产物：DroidCar.app 与 DroidCar-<version>-mac-universal.dmg

# 2. 运行 Mac 端单元测试
cd MacHost && swift test

# 3. 构建 Android 端（需 JDK 17 + Android SDK）
./scripts/build_android.sh
# 产物：AndroidClient/app/build/outputs/apk/debug/app-debug.apk
```

---

## 自愿赞赏与支持维护

安航（DroidCar）坚持免费开源（MIT），不设任何收费功能或特权限制。如果本项目的汉化、纯局域网改造与持续维护帮到了你，欢迎点个 **Star** 或自愿赞助一杯咖啡（完全自愿，不影响任何功能使用）：

| 微信赞赏 | 支付宝赞赏 |
| :---: | :---: |
| <img src="resources/donate/wechat.png" alt="微信赞赏码" width="200"/> | <img src="resources/donate/alipay.png" alt="支付宝赞赏码" width="200"/> |

- GitHub Sponsors：[@SymbolLong](https://github.com/sponsors/SymbolLong)

---

## 开源协议与隐私

- 开源协议：**MIT License**，详见 [LICENSE](./LICENSE)。
- 隐私说明：详见 [PRIVACY_POLICY.md](./PRIVACY_POLICY.md)。
