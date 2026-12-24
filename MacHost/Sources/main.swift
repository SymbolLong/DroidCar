import Foundation
import AppKit

print("🚀 安航 (DroidCar) 启动中...")

// Entry point
let app = NSApplication.shared
let delegate = AppDelegate()

// Setup main menu for keyboard shortcuts (Command+Q, etc.)
let mainMenu = NSMenu()

// App menu
let appMenu = NSMenu()
let appMenuItem = NSMenuItem()
appMenuItem.submenu = appMenu

let aboutItem = NSMenuItem(title: "关于安航", action: #selector(AppDelegate.showAbout), keyEquivalent: "")
aboutItem.target = delegate
appMenu.addItem(aboutItem)

appMenu.addItem(NSMenuItem.separator())

let restartItem = NSMenuItem(title: "重启安航", action: #selector(AppDelegate.restartApp), keyEquivalent: "")
restartItem.target = delegate
appMenu.addItem(restartItem)

appMenu.addItem(NSMenuItem(title: "退出安航", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
mainMenu.addItem(appMenuItem)

// Edit menu (for standard text editing shortcuts)
let editMenu = NSMenu(title: "编辑")
let editMenuItem = NSMenuItem()
editMenuItem.submenu = editMenu
editMenu.addItem(NSMenuItem(title: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
editMenu.addItem(NSMenuItem(title: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
editMenu.addItem(NSMenuItem(title: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
editMenu.addItem(NSMenuItem(title: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
mainMenu.addItem(editMenuItem)

app.mainMenu = mainMenu
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
