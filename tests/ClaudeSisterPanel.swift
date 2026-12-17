import AppKit

// Exercise a visible panel via its real menu and capture only the app's own view.
@main struct PanelCheck {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let files = CommandLine.arguments
        let renderer = try SisterRenderer(art: URL(fileURLWithPath: files[1]))
        let domain = "XiaoJuTuan.panel-test." + UUID().uuidString
        let prefs = UserDefaults(suiteName: domain)!
        prefs.set("zh", forKey: "language")
        defer { prefs.removePersistentDomain(forName: domain) }
        let pet = SisterWindow(renderer: renderer, preferences: prefs)
        let window = pet.panel
        let view = window.contentView!
        let dir = URL(fileURLWithPath: files[2], isDirectory: true)
        func run(_ seconds: Double) {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
            window.displayIfNeeded()
        }
        func screenshot(_ name: String) throws -> Data {
            let image = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: image)
            let png = image.representation(using: .png, properties: [:])!
            try png.write(to: dir.appendingPathComponent(name + ".png"))
            return png
        }
        func require(_ condition: Bool, _ message: String) {
            if !condition {
                fputs("FAIL  \(message)\n", stderr)
                exit(1)
            }
        }

        run(0.25)
        require(window.isVisible && !window.isOpaque && !window.isKeyWindow, "transparent non-key panel")
        require(window.frame.width == 124 && window.frame.height == 190, "small launch has the two distinct statuses")
        require(window.screen?.visibleFrame.contains(window.frame) == true, "on-screen launch")
        let menu = pet.menu()
        func select(_ tag: Int) {
            let target = tag >= 100 ? menu.item(withTag: 12)!.submenu! : menu
            let index = target.indexOfItem(withTag: tag)
            require(index >= 0, "missing demo menu item \(tag)")
            target.performActionForItem(at: index)
        }
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let withMeters = window.frame
        require(menu.item(withTag: 60)?.state == .on, "host load enabled on first launch")
        require(pet.load?.cpu == nil, "first CPU sample has no baseline")
        run(2.2)
        require(
            (0...100).contains(pet.load?.cpu ?? -1) && (0...100).contains(pet.load?.ram ?? -1),
            "fresh whole-machine measurements")
        print(pet.load!.summary)
        require(pet.state == (pet.code?.task ?? .unknown) && renderer.look == .mochi, "only use current evidence")
        require(
            pet.application == DesktopPresence.current() && menu.item(withTag: 11)?.state == .on,
            "launch follows the actual desktop application")
        require(view.toolTip?.contains("Code") == true, "announce the task source")
        if pet.code == .lastIdle {
            require(view.toolTip?.contains("上次记录为空闲") == true && pet.state == .unknown, "historical idle is labeled")
        }
        print("Desktop observation: \(pet.application!.summary(pet.code, trackCode: true))")
        _ = try screenshot("local-with-meters")
        select(61)
        run(0.1)
        require(view.toolTip?.contains("XiaoJuTuan") == true && pet.menu().item(withTag: 11)?.title == "Follow local Code", "English UI")
        require(prefs.string(forKey: "language") == "en" && pet.menu().item(withTag: 61)?.title.contains("中文") == true, "English choice persists")
        _ = try screenshot("english-with-meters")
        select(61)
        run(0.1)
        require(prefs.string(forKey: "language") == "zh" && pet.menu().item(withTag: 11)?.title == "跟随本机 Code", "Chinese UI restored")
        select(13)
        run(0.08)
        require(pet.menu().item(withTag: 13)?.state == .on && pet.code == nil, "disable reading Code")
        require(view.toolTip?.contains("任务检测已关") == true, "explain the privacy switch")
        require(prefs.object(forKey: "trackCode") as? Bool == false, "persist application-only mode")
        _ = try screenshot("local-only")
        select(103)
        run(0.08)
        require(pet.application == nil && pet.state == .approval, "manual label is isolated from source selection")
        select(13)
        run(0.08)
        require(pet.application == DesktopPresence.current() && pet.state == .unknown, "return to app-only")
        select(11)
        run(0.08)
        require(pet.menu().item(withTag: 11)?.state == .on && pet.menu().item(withTag: 13)?.state == .off,
                "immediately follow desktop Code")
        require(prefs.object(forKey: "trackCode") as? Bool == true, "persist Code selection")
        select(60)
        run(0.1)
        require(
            pet.load == nil && window.frame.height == 162 && pet.menu().item(withTag: 60)?.state == .off,
            "disabling load restores the compact pane")
        require(window.frame.maxY == withMeters.maxY, "collapsing load keeps the pet in place")
        require(prefs.object(forKey: "showMeters") as? Bool == false, "save disabled preference")
        run(2.25)
        require(pet.load == nil, "no samples while disabled")
        require(pet.application == DesktopPresence.current(), "host toggle does not change the app signal")
        _ = try screenshot("local-compact")
        let appearance = menu.item(withTag: 50)?.submenu
        require(appearance?.numberOfItems == 5, "Mochi and the four other looks")
        select(103)
        var images = Set<Data>()
        for i in SisterLook.allCases.indices {
            appearance?.performActionForItem(at: i)
            run(0.16)
            require(pet.state == .approval, "changing the look preserves the prompt")
            require(prefs.string(forKey: "sisterLook") == SisterLook.allCases[i].rawValue, "save look")
            require(pet.menu().item(withTag: 50)?.submenu?.item(at: i)?.state == .on, "selected look")
            images.insert(try screenshot("look-\(i)"))
        }
        require(images.count == SisterLook.allCases.count, "distinct miniatures")
        let second = SisterWindow(renderer: renderer, preferences: prefs)
        require(second.load == nil && second.panel.frame.height == 162, "reopen with meters off")
        second.panel.orderOut(nil)
        appearance?.performActionForItem(at: 0)
        select(60)
        require(prefs.object(forKey: "showMeters") as? Bool == true, "save enabled preference")
        require(pet.load?.cpu == nil && pet.state == .approval, "re-enable clears CPU history, keeps prompt")
        run(2.22)
        require(pet.load?.cpu != nil, "CPU resumes with a new baseline")
        require(window.frame.height == 176 && window.frame.maxY == withMeters.maxY, "preserve top edge in demos")
        require(pet.application == nil && pet.menu().item(withTag: 11)?.state == .off, "a demo is clearly separate")
        print(
            "Visible \(Int(window.frame.width))×\(Int(window.frame.height)) pt, \(window.backingScaleFactor)x, reduced motion \(reduced)"
        )
        for (i, state) in SisterState.allCases.enumerated() {
            select(100 + i)
            run(0.08)
            let a = try screenshot("\(state.rawValue)-start")
            run(state == .running ? 1.44 : state == .done ? 1.39 : 0.86)
            require(pet.state == state, "wrong status after scene switch to \(state)")
            let b = try screenshot(state.rawValue)
            if [.running, .approval, .input, .done].contains(state) {
                if !reduced { require(a != b, "motion for \(state)") }
            }
        }
        let sizes = menu.item(withTag: 20)!.submenu!
        for (index, width) in [124, 172, 228, 282].enumerated() {
            sizes.performActionForItem(at: index)
            run(0.1)
            require(window.frame.width == CGFloat(width), "width \(width)")
            require(window.screen?.visibleFrame.contains(window.frame) == true, "screen fit at \(width)")
        }
        select(30)
        require(window.frame.width == 124, "return to small size")
        select(10)
        run(0.25)
        require(pet.state == .running, "tour starts in working")
        select(103)
        run(0.65)
        require(pet.state == .approval, "manual approval interrupts playback")
        select(104)
        run(1.3)
        require(pet.state == .done, "explicit simulated success")
        select(11)
        run(0.14)
        require(pet.application == DesktopPresence.current() && pet.state != .done, "no completion leak")
        require(
            view.toolTip?.contains("Code") == true && view.toolTip?.contains("已完成") == false,
            "remove the demo status from the live tooltip")
        require(window.frame == withMeters, "restore the original local frame after a demo")
        _ = try screenshot("local-after-done")
        for (index, width) in [124, 172, 228, 282].enumerated() {
            sizes.performActionForItem(at: index)
            run(0.1)
            require(window.screen?.visibleFrame.contains(window.frame) == true, "local screen fit at \(width)")
            _ = try screenshot("local-\(width)")
        }
        select(30)
        print("PASS  Code mode, application only, compact layout, all sizes, return from a simulated success")
        select(10)
        var scenes = [SisterState]()
        let deadline = ProcessInfo.processInfo.systemUptime + 42
        while pet.application == nil && ProcessInfo.processInfo.systemUptime < deadline {
            if scenes.last != pet.state { scenes.append(pet.state) }
            run(0.15)
        }
        require(
            scenes == [
                .running, .input, .running, .approval, .running, .done, .idle,
                .running, .failed, .running, .interrupted, .running, .offline, .unknown,
            ],
            "the visible tour must not end early or show extra completions")
        require(pet.application == DesktopPresence.current() && pet.state == (pet.code?.task ?? .unknown), "tour resumes local mode")
        require(pet.menu().item(withTag: 11)?.state == .on, "local mode checked after tour")
        require(window.frame == withMeters, "tour returns to original location")
        _ = try screenshot("local-after-tour")
        print("PASS  39-second visible tour and automatic return to local presence")
        print(pet.load!.summary)
        print(
            "PASS  visible panel, timer, live meter toggle, preferences, five looks, nine scenes, four sizes, reset and interruption"
        )
        window.orderOut(nil)
        // Keep fixture-only windows off screen. The real panel above uses native observations only.
        prefs.set(false, forKey: "trackCode")
        var signal = CodeSignal.busy
        var reads = 0
        let fixture = SisterWindow(renderer: renderer, preferences: prefs, readDesktop: { .open },
                                   readCode: { reads += 1; return signal }, show: false)
        require(reads == 0 && fixture.code == nil, "app-only preference survives relaunch")
        let live = fixture.menu()
        func details() -> [String] {
            let items = fixture.menu().item(withTag: 14)!.submenu!.items.filter { !$0.isSeparatorItem }
            require(items.allSatisfy { !$0.isEnabled && $0.action == nil }, "source info never invokes a task action")
            return items.map(\.title)
        }
        require(details().contains("Chat · 检测已关闭") && details().contains("Cowork · 尚未接入"), "separate surfaces")
        require(details().contains("Code 检测已关闭"), "paused information")
        live.performActionForItem(at: live.indexOfItem(withTag: 11))
        require(fixture.state == .running && reads == 1, "first Code sample")
        require(details().contains("本次收到过 · 工作中"), "in-memory evidence of supported source")
        for next in [CodeSignal.approval, .input, .busy, .idle, .lastIdle, .noSession, .stale, .invalid] {
            signal = next
            run(1.86)
            require(fixture.code == next && fixture.state == next.task, "timer applies \(next)")
            require(fixture.panel.contentView?.toolTip?.contains("Code " + next.title) == true, "tooltip \(next)")
            require(fixture.menu().item(withTag: -2)?.title.contains("Code " + next.title) == true, "menu \(next)")
            require(!fixture.panel.isVisible && fixture.state != .done, "test snapshots remain invisible to the user")
        }
        print("PASS  persisted privacy switch and automatic Code updates without a mode change")
        require(details().contains("本次收到过 · 工作中、等输入、待审批、空闲"), "ordered evidence, excluding unavailable")
        live.performActionForItem(at: live.indexOfItem(withTag: 13))
        require(!details().contains { $0.contains("本次收到过") }, "disabled detection clears the category list")
    }
}
