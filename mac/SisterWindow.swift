import AppKit

private final class SisterView: NSView {
    weak var pet: SisterWindow?
    private var origin = NSPoint.zero, start = NSPoint.zero
    private var moved = false
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ rect: NSRect) {
        NSGraphicsContext.current?.cgContext.clear(bounds)
        pet?.paint(size: bounds.size)
    }

    override func mouseDown(with event: NSEvent) {
        start = NSEvent.mouseLocation
        origin = window?.frame.origin ?? .zero
        moved = false
    }

    override func mouseDragged(with event: NSEvent) {
        let p = NSEvent.mouseLocation
        let dx = p.x - start.x
        let dy = p.y - start.y
        guard moved || hypot(dx, dy) > 3 else { return }
        moved = true
        window?.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        if moved { pet?.fit() } else { rightMouseDown(with: event) }
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let pet else { return }
        NSMenu.popUpContextMenu(pet.menu(), with: event, for: self)
    }
}

final class SisterWindow: NSObject {
    static var appTitle: String { localized("小橘团", "XiaoJuTuan") }
    let panel = NSPanel(
        contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered, defer: false)
    private let view = SisterView()
    private var renderer: SisterRenderer
    private let preferences: UserDefaults?
    private let widths: [CGFloat] = [124, 172, 228, 282]
    private var widthIndex = 0
    private var timer: Timer?
    private var loadTimer: Timer?
    private var host = HostUsage()
    private(set) var load: MachineLoad?
    private var feed: SisterFeed
    private let readChat: () -> ChatSignal
    private var chatEpoch = 0
    private var readingChat = false
    private var nextChat: TimeInterval = 0
    private var drawnPresence: DesktopPresence?
    private var drawnCode: CodeSignal?
    private var drawnChat: ChatSignal?
    private var drawnChatTracking = false
    private var drawnTracking = true
    private var pose = Pose(.idle, at: 0)
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    var state: SisterState { feed.task }
    var application: DesktopPresence? { feed.application }
    var code: CodeSignal? { feed.code }
    var chat: ChatSignal? { feed.chat }
    private var summary: String? {
        guard let app = application else { return nil }
        let info = app.summary(code, trackCode: feed.tracksCode)
        guard feed.tracksChat, app == .open else { return info }
        return info + " · Chat " + (chat?.title ?? localized("检测中", "Checking"))
    }

    init(
        renderer: SisterRenderer, preferences: UserDefaults? = nil,
        readDesktop: @escaping () -> DesktopPresence = DesktopPresence.current,
        readCode: @escaping () -> CodeSignal = DesktopCode.current,
        readChat: @escaping () -> ChatSignal = DesktopChat.current, show: Bool = true
    ) {
        self.renderer = renderer
        self.preferences = preferences
        self.readChat = readChat
        self.feed = SisterFeed(readCode: readCode, readDesktop: readDesktop)
        super.init()
        PetLanguage.current = preferences?.string(forKey: "language").flatMap(PetLanguage.init(rawValue:)) ?? PetLanguage.system
        panel.title = Self.appTitle
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = view
        view.pet = self
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.image)
        let chatDefault = Bundle.main.object(forInfoDictionaryKey: "XJTDefaultChat") as? Bool ?? false
        feed.follow(at: now, trackCode: preferences?.object(forKey: "trackCode") as? Bool ?? true,
                    trackChat: preferences?.object(forKey: "trackChat") as? Bool ?? chatDefault)
        setMeters(preferences?.object(forKey: "showMeters") as? Bool ?? true)
        resize(reset: true)
        update()
        if show { panel.orderFrontRegardless() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(fit),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(motionChanged(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    }

    deinit {
        timer?.invalidate()
        loadTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    private func resize(reset: Bool = false, anchorTop: Bool = false) {
        let w = widths[widthIndex]
        let h = w + SisterRenderer.captionHeight(width: w, meters: load != nil, local: application != nil)
        let area = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 720)
        let x = reset ? area.maxX - w - 24 : panel.frame.midX - w / 2
        // Reserve room for both optional rows when resetting. Returning from
        // a compact demo then keeps the pet anchored above the Dock.
        let fullHeight = w + SisterRenderer.captionHeight(width: w, meters: true, local: true)
        let resetY = area.minY + 26 + fullHeight - h
        let y = reset ? resetY : anchorTop ? panel.frame.maxY - h : panel.frame.minY
        panel.setFrame(NSRect(x: round(x), y: round(y), width: w, height: h), display: true)
        fit()
    }

    @objc func fit() {
        let f = panel.frame
        guard let screen = (panel.screen ?? NSScreen.main)?.visibleFrame else { return }
        panel.setFrameOrigin(
            NSPoint(
                x: min(max(f.minX, screen.minX), screen.maxX - f.width),
                y: min(max(f.minY, screen.minY), screen.maxY - f.height)))
    }

    func paint(size: CGSize) {
        renderer.draw(pose, size: size, load: load, application: application, code: code,
                      trackCode: feed.tracksCode, chat: chat)
    }

    // Sample whole-machine counters independently of animation frames and mock task data.
    private func setMeters(_ enabled: Bool) {
        loadTimer?.invalidate()
        loadTimer = nil
        host = HostUsage()
        if enabled {
            let clock = Timer(timeInterval: 2.1, repeats: true) { [weak self] _ in self?.readHost() }
            clock.tolerance = 0.09
            loadTimer = clock
            RunLoop.main.add(clock, forMode: .common)
            readHost()
        } else {
            load = nil
            updateLabel()
        }
        view.needsDisplay = true
    }

    private func readHost() {
        guard loadTimer != nil else { return }
        let values = host.read()
        let fresh = MachineLoad(cpu: values.cpu, ram: values.ram)
        if load != fresh {
            load = fresh
            updateLabel()
            view.needsDisplay = true
        }
    }

    private func updateLabel() {
        let text = summary ?? (localized("演示 · ", "Demo · ") + state.title)
        let title = Self.appTitle + " · " + text
        let readings = load.map { "\n" + $0.summary } ?? ""
        view.setAccessibilityLabel(title + readings)
        let hint: String
        if application == nil { hint = localized("仅为动画演示。点按可返回本机状态。", "Simulated animation. Click to return to local tracking.") }
        else if !feed.tracksCode { hint = localized("只检测 Claude 是否打开，未读取任务状态。", "Only checking whether Claude is open. Task tracking is off.") }
        else { hint = code?.explanation ?? localized("等待 Claude 桌面版启动。无法判断登录或网络状态。", "Waiting for Claude Desktop. Sign-in and connectivity are unknown.") }
        view.toolTip = title + readings + "\n" + hint + (chat.map { "\nChat · " + $0.explanation } ?? "")
    }

    @objc private func motionChanged(_ notification: Notification) { update() }

    private func schedule(fps: Int) {
        let step = 1.0 / Double(fps)
        guard timer?.timeInterval != step else { return }
        timer?.invalidate()
        let next = Timer(timeInterval: step, repeats: true) { [weak self] _ in self?.update() }
        next.tolerance = 0.008
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    // Keep Electron accessibility calls off the animation thread. At most one
    // read can be in flight. Results from a previous mode are discarded.
    private func invalidateChat() {
        chatEpoch &+= 1
        nextChat = 0
    }

    private func pollChat(at t: TimeInterval) {
        guard feed.tracksChat && application == .open, !readingChat, t >= nextChat else { return }
        let epoch = chatEpoch
        let source = readChat
        readingChat = true
        nextChat = t + 0.55
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let result = source()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.readingChat = false
                let completed = self.now
                guard self.chatEpoch == epoch, completed - t < 1, self.application == .open,
                      self.feed.tracksChat else { return }
                self.feed.reportChat(result, at: completed)
                if result == .needsAccess { self.nextChat = completed + 1.5 }
                self.update()
            }
        }
    }

    private func update() {
        let t = now
        feed.advance(to: t)
        if drawnPresence == .open && application != .open { invalidateChat() }
        pollChat(at: t)
        let captionChanged = drawnPresence != application || drawnCode != code || drawnTracking != feed.tracksCode
            || drawnChat != chat || drawnChatTracking != feed.tracksChat
        let resizeForMode = timer != nil && (drawnPresence == nil) != (application == nil)
        drawnPresence = application
        drawnCode = code
        drawnChat = chat
        drawnChatTracking = feed.tracksChat
        drawnTracking = feed.tracksCode
        let posture = feed.poseState
        if timer == nil || captionChanged || posture != pose.state { updateLabel() }
        let elapsed = t - feed.poseSince
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let next = Pose(posture, at: elapsed, still: reduced, review: code == .otherWait)
        schedule(fps: Pose.frameRate(next.review ? .input : posture, at: elapsed, still: reduced))
        if next != pose || captionChanged || view.toolTip == nil {
            pose = next
            view.needsDisplay = true
        }
        if resizeForMode { resize(anchorTop: true) }
    }

    private func sources() -> NSMenu {
        let info = NSMenu()
        info.autoenablesItems = false
        func line(_ text: String) {
            let row = NSMenuItem(title: text, action: nil, keyEquivalent: "")
            row.isEnabled = false
            info.addItem(row)
        }
        line(localized("Claude Code · 桌面版 · 本机", "Claude Code · Desktop · Local"))
        if !feed.tracksCode { line(localized("Code 检测已关闭", "Code tracking is off")) }
        else if feed.demo != nil { line(localized("正在演示，Code 检测已暂停", "Demo active · Code tracking paused")) }
        else { line(code?.explanation ?? localized("等待 Claude 桌面版启动。", "Waiting for Claude Desktop to open.")) }
        if feed.tracksCode {
            let seen = CodeSignal.reported.filter { feed.seen.contains($0) }.map(\.title)
            let pending = code == .lastIdle ? localized("等待新的任务状态", "Waiting for a fresh update") : localized("本次尚未收到任务状态", "No task activity received yet")
            line(seen.isEmpty ? pending : localized("本次收到过 · ", "Seen this run · ") + seen.joined(separator: localized("、", ", ")))
        }
        info.addItem(.separator())
        if !feed.tracksChat { line(localized("Chat · 检测已关闭", "Chat · Tracking off")) }
        else if feed.demo != nil { line(localized("Chat · 演示期间暂停", "Chat · Paused for demo")) }
        else if let chat {
            line("Chat · " + chat.title)
            line(chat.explanation)
            if feed.seenChat.contains(.replying) {
                line(localized("本次已检测到 Chat 回复", "Chat reply observed this run"))
            }
        } else { line(localized("Chat · 等待聊天窗口", "Chat · Waiting for a window")) }
        line(localized("Cowork · 尚未接入", "Cowork · Not connected"))
        info.addItem(.separator())
        line(localized("只读状态，审批请回 Claude 操作", "Read-only · Review approvals in Claude"))
        return info
    }

    func menu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        @discardableResult func add(
            _ label: String, _ tag: Int, checked: Bool = false,
            to target: NSMenu? = nil
        ) -> NSMenuItem {
            let item = NSMenuItem(title: label, action: #selector(selectScene(_:)), keyEquivalent: "")
            item.target = self
            item.tag = tag
            item.state = checked ? .on : .off
            (target ?? menu).addItem(item)
            return item
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "XJTRelease") as? String
        add(Self.appTitle + (version.map { " · " + $0 } ?? ""), -1).isEnabled = false
        add(summary ?? localized("正在演示，审批仅提示", "Demo active · Alerts only"), -2).isEnabled = false
        let both = add(localized("跟随 Chat 和本机 Code", "Follow Chat and local Code"), 15,
                       checked: application != nil && feed.tracksChat)
        both.toolTip = localized("通过辅助功能只读聊天输入区的按钮状态。不读正文，不代点。", "Read Chat button status via Accessibility. No messages or clicks.")
        if chat == .needsAccess {
            let help = add(localized("为 Chat 开启辅助功能…", "Allow Accessibility for Chat…"), 16)
            help.toolTip = ChatSignal.needsAccess.explanation
        }
        let follow = add(localized("跟随本机 Code", "Follow local Code"), 11, checked: application != nil && feed.tracksCode && !feed.tracksChat)
        follow.toolTip = localized("只读 Claude 桌面版的本机 Code 状态。审批请回到 Claude 操作。", "Read local Claude Desktop Code activity. Review requests in Claude.")
        let only = add(localized("仅看应用开关", "App presence only"), 13, checked: application != nil && !feed.tracksCode)
        only.toolTip = localized("关闭 Chat 和 Code 检测，只查看 Claude 桌面应用是否运行。", "Stop tracking Chat and Code and only check whether Claude Desktop is running.")
        add(localized("接入情况", "Connection details"), 14).submenu = sources()
        menu.addItem(.separator())
        add(localized("自动演示一轮（39 秒）", "Play one tour (39 seconds)"), 10, checked: feed.demo != nil && feed.demo?.choice == nil)
        let scenes = NSMenu()
        for (i, scene) in SisterState.allCases.enumerated() {
            add(scene.title, 100 + i, checked: feed.demo?.choice == scene, to: scenes)
        }
        add(localized("手动演示", "Try a scene"), 12).submenu = scenes
        menu.addItem(.separator())
        let looks = NSMenu()
        for (i, look) in SisterLook.allCases.enumerated() {
            add(look.title, 70 + i, checked: renderer.look == look, to: looks)
        }
        add(localized("外观", "Appearance"), 50).submenu = looks
        let meters = add(localized("显示本机负载 · CPU / 内存", "Show Mac CPU and memory"), 60, checked: load != nil)
        meters.toolTip = localized("显示整台 Mac 的 CPU 使用率和已用物理内存估计占比。关闭后停止采样。", "Show Mac CPU usage and estimated RAM usage. Turn off to stop sampling.")
        menu.addItem(.separator())
        let sizes = NSMenu()
        for (i, w) in widths.enumerated() {
            add("\(Int(w)) pt", 40 + i, checked: widthIndex == i, to: sizes)
        }
        add(localized("大小", "Size"), 20).submenu = sizes
        add(localized("Switch to English", "切换到简体中文"), 61)
        add(localized("恢复小尺寸并回到右下角", "Reset to small size at bottom right"), 30)
        menu.addItem(.separator())
        add(localized("退出小橘团", "Quit XiaoJuTuan"), 0).keyEquivalent = "q"
        return menu
    }

    @objc private func selectScene(_ item: NSMenuItem) {
        switch item.tag {
        case 61:
            PetLanguage.current = PetLanguage.current == .zh ? .en : .zh
            preferences?.set(PetLanguage.current.rawValue, forKey: "language")
            panel.title = Self.appTitle
            updateLabel()
            view.needsDisplay = true
        case 60:
            setMeters(load == nil)
            preferences?.set(load != nil, forKey: "showMeters")
            resize(anchorTop: true)
        case 70..<(70 + SisterLook.allCases.count):
            let selected = SisterLook.allCases[item.tag - 70]
            do {
                renderer = try SisterRenderer(art: renderer.art, look: selected)
                preferences?.set(selected.rawValue, forKey: "sisterLook")
                updateLabel()
                view.needsDisplay = true
            } catch {
                let alert = NSAlert(error: error)
                alert.messageText = localized("无法打开这套外观，已保留原外观。", "Could not load this look. Your current look is unchanged.")
                alert.runModal()
            }
        case 16:
            // The user explicitly selected the permission item. Never prompt at startup.
            guard chat == .needsAccess && feed.tracksChat else { return }
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        case 11, 13, 15:
            invalidateChat()
            feed.follow(at: now, trackCode: item.tag != 13, trackChat: item.tag == 15)
            preferences?.set(feed.tracksCode, forKey: "trackCode")
            preferences?.set(feed.tracksChat, forKey: "trackChat")
        case 10: feed.rehearse(nil, at: now)
        case 100..<(100 + SisterState.allCases.count):
            feed.rehearse(SisterState.allCases[item.tag - 100], at: now)
        case 40..<(40 + widths.count):
            widthIndex = item.tag - 40
            resize()
        case 30:
            widthIndex = 0
            resize(reset: true)
        case 0: NSApp.terminate(nil)
        default: return
        }
        update()
    }
}
