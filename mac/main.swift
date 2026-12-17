import AppKit

final class XiaoJuTuanApp: NSObject, NSApplicationDelegate {
    private var pet: SisterWindow?
    private var book: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            guard let resources = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
            let preferences = UserDefaults.standard
            let look = preferences.string(forKey: "sisterLook").flatMap(SisterLook.init(rawValue:)) ?? .mochi
            let art = try SisterRenderer(art: resources.appendingPathComponent("Art"), look: look)
            pet = SisterWindow(renderer: art, preferences: preferences)
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            book = item
            item.button?.image = NSImage(
                systemSymbolName: "book.fill",
                accessibilityDescription: "小橘团 XiaoJuTuan")
            item.button?.toolTip = "小橘团 XiaoJuTuan"
            item.button?.target = self
            item.button?.action = #selector(showMenu)
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = localized("未能加载外观。请重新下载小橘团。", "Missing artwork. Please download a fresh copy of XiaoJuTuan.")
            alert.runModal()
            NSApp.terminate(nil)
        }
    }

    @objc private func showMenu() {
        guard let button = book?.button else { return }
        pet?.menu().popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height), in: button)
    }
}

let app = NSApplication.shared
let delegate = XiaoJuTuanApp()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
