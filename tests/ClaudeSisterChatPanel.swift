import AppKit

private final class ChatFixture {
    private let lock = NSLock()
    private var value = ChatSignal.ready
    private var offMain = true
    private var count = 0
    func set(_ next: ChatSignal) { lock.lock(); value = next; lock.unlock() }
    func snapshot() -> (Int, Bool) { lock.lock(); defer { lock.unlock() }; return (count, offMain) }
    func read() -> ChatSignal {
        lock.lock()
        count += 1
        offMain = offMain && !Thread.isMainThread
        let captured = value
        lock.unlock()
        Thread.sleep(forTimeInterval: 0.04)
        return captured
    }
}

@main struct ChatPanelCheck {
    static func main() throws {
        func require(_ value: Bool, _ description: String) {
            if !value { fputs("FAIL  \(description)\n", stderr); exit(1) }
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let art = URL(fileURLWithPath: CommandLine.arguments[1])
        let domain = "XiaoJuTuan.chat-test." + UUID().uuidString
        let prefs = UserDefaults(suiteName: domain)!
        prefs.set("zh", forKey: "language")
        defer { prefs.removePersistentDomain(forName: domain) }
        let dir = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
        let source = ChatFixture()
        var appState = DesktopPresence.missing
        var code = CodeSignal.lastIdle
        let pet = SisterWindow(renderer: try SisterRenderer(art: art), preferences: prefs,
                               readDesktop: { appState }, readCode: { code }, readChat: source.read, show: false)
        let view = pet.panel.contentView!
        func run(_ seconds: Double) {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
        }
        func capture(_ name: String) throws -> Data {
            let image = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: image)
            let bytes = image.representation(using: .png, properties: [:])!
            try bytes.write(to: dir.appendingPathComponent(name + ".png"))
            return bytes
        }
        func select(_ tag: Int) {
            let menu = pet.menu()
            let index = menu.indexOfItem(withTag: tag)
            require(index >= 0 && menu.items[index].isEnabled, "cannot enable Chat alongside local Code")
            menu.performActionForItem(at: index)
        }
        require(pet.menu().item(withTag: 11)?.state == .on, "existing Code preference is respected")
        select(15)
        require(prefs.bool(forKey: "trackChat") && prefs.bool(forKey: "trackCode"),
                "remember the user's opt-in to Chat and Code")
        require(pet.menu().item(withTag: 15)?.state == .on && pet.state == .unknown,
                "missing desktop app cannot produce a Chat task")
        select(13)
        require(!prefs.bool(forKey: "trackChat") && !prefs.bool(forKey: "trackCode"),
                "app-only disables both detectors")
        appState = .open
        select(11)
        run(0.2)
        require(source.snapshot().0 == 0, "Code-only mode never reads Chat")
        select(15)
        run(0.2)
        require(pet.chat == .ready && pet.state == .unknown, "real timer picks up composer readiness")
        require(source.snapshot().1 && pet.panel.frame.width == 124, "read on worker queue at default size")
        require(view.toolTip?.contains("Chat 待机") == true, "label the task source")
        _ = try capture("chat-ready-fixture")
        source.set(.replying)
        run(0.95)
        require(pet.chat == .replying && pet.state == .running, "reply triggers book")
        let page1 = try capture("chat-reply-start-fixture")
        run(1.22)
        let page2 = try capture("chat-reply-page-fixture")
        require(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || page1 != page2, "page turns over time")
        require(pet.menu().item(withTag: -2)?.title.contains("Chat 回复中") == true, "real menu updates")
        code = .approval
        run(1.85)
        require(pet.state == .approval && pet.chat == .replying, "do not hide a Code approval")
        _ = try capture("chat-with-approval-fixture")
        source.set(.needsAccess)
        code = .lastIdle
        run(1.8)
        require(pet.chat == .needsAccess && pet.menu().item(withTag: 16)?.isEnabled == true,
                "offer permission help without requesting automatically")
        require(pet.state != .done && view.toolTip?.contains("辅助功能") == true, "no completion, help on hover")
        require(view.toolTip?.contains("设备控制和数据访问") == true &&
                pet.menu().item(withTag: 16)?.toolTip?.contains("隐私与安全") == true,
                "show the current and earlier macOS permission names without granting access")
        _ = try capture("chat-permission-fixture")
        select(61)
        run(0.12)
        _ = try capture("chat-permission-en-fixture")
        require(view.toolTip?.contains("Privacy & Security") == true && view.toolTip?.contains("Accessibility") == true,
                "provide the English permission path")
        select(61)
        source.set(.replying)
        select(15)
        select(13)
        run(0.35)
        require(pet.chat == nil && pet.state == .unknown && pet.menu().item(withTag: 16) == nil,
                "discard an in-flight read after opt-out")
        let old = source.snapshot().0
        run(0.85)
        require(source.snapshot().0 == old, "stop polling while disabled")
        select(15)
        run(0.2)
        select(10)
        let before = source.snapshot().0
        run(0.9)
        require(pet.application == nil && pet.chat == nil && source.snapshot().0 == before,
                "demo disables the live reader")
        select(11)
        require(pet.chat == nil && !prefs.bool(forKey: "trackChat"), "Code-only removes Chat results")
        print("PASS  Chat opt-in, asynchronous sampling, prompt priority, animation, permission and mode isolation")
    }
}
