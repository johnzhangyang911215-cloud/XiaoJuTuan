import AppKit
import ApplicationServices

/// A deliberately small read-only surface. Text values, selection, URL, titles,
/// actions and AX notifications are not part of it.
protocol ComposerNode {
    var role: String { get }
    var classes: [String] { get }
    var children: [Self] { get }
    func button(desktopPrompt: Bool) -> ChatSignal
}

enum Composer {
    /// Match known composer layouts only within the desktop's primary Claude pane.
    /// The transcript has a second epitaxy-root. Never search inside it.
    static func read<N: ComposerNode>(_ window: N, budget: Int = 140, allowProject: Bool = false) -> ChatSignal {
        var remaining = budget
        func find(_ node: N, _ marker: String, _ depth: Int) -> N? {
            guard depth > 0 else { return nil }
            let nodes = node.children
            guard nodes.count <= 16 else { return nil }
            for child in nodes.reversed() {
                guard remaining > 0 else { return nil }
                remaining -= 1
                let role = child.role
                if marker == "AXWebArea" && role == marker { return child }
                guard role == "AXGroup" || (marker == "AXWebArea" && role == "AXScrollArea") else { continue }
                let names = child.classes
                if names.contains(marker) { return child }
                if names.contains(where: {
                    ["sr-only", "dframe-sidebar", "dframe-pane-secondary", "epitaxy-root",
                     "epitaxy-prompt-input", "cds-composer-leading", "cds-composer-trailing"].contains($0)
                }) { continue }
                if let found = find(child, marker, depth - 1) { return found }
            }
            return nil
        }
        guard window.role == "AXWindow",
              let web = find(window, "AXWebArea", 14),
              let content = find(web, "dframe-content", 9),
              let pane = find(content, "dframe-pane-primary", 4) else { return .unavailable }
        guard let chat = find(pane, "epitaxy-root", 3) else {
            // Standard Chat has a dedicated bottom dock. The dictation button
            // stays available even while Claude replies; it is never a signal.
            if let dock = find(pane, "low-window-card-dock", 8) {
                return standard(dock, remaining: &remaining)
            }
            // The other layout on Desktop 19.28495.1 has a title row and
            // composer banner instead of a bottom dock. Only readiness was
            // verified here. Reuse the same editor checks and node budget.
            let banner = "[--composer-banners-h:calc(var(--composer-banners-host-h,0px)_+_var(--composer-banners-composer-h,0px))]"
            guard find(pane, "shell-title-row", 6) != nil,
                  let box = find(pane, banner, 6),
                  standard(box, remaining: &remaining) == .ready else { return .unavailable }
            return .ready
        }
        // Project/Cowork and standard Chat are separate surfaces. Keep this
        // adapter out of live use until its active controls are verified.
        guard allowProject, let footer = find(chat, "code-column-measure", 11), footer.classes.contains("shrink-0"),
              let prompt = find(footer, "epitaxy-prompt", 5),
              let box = find(prompt, "rounded-composer", 3),
              find(box, "epitaxy-prompt-input", 8) != nil,
              let actions = find(box, "cds-composer-trailing", 4) else { return .unavailable }

        var matches = [ChatSignal]()
        func inspect(_ node: N, _ depth: Int) -> Bool {
            guard depth > 0 else { return false }
            let nodes = node.children
            guard nodes.count <= 8 else { return false }
            for child in nodes {
                guard remaining > 0 else { return false }
                remaining -= 1
                switch child.role {
                case "AXButton" where child.classes.contains("cds-btn"):
                    let signal = child.button(desktopPrompt: true)
                    if signal == .replying || signal == .ready { matches.append(signal) }
                case "AXGroup":
                    if !child.classes.contains("sr-only") && !inspect(child, depth - 1) { return false }
                default: break
                }
            }
            return true
        }
        guard inspect(actions, 6), matches.count == 1 else { return .unavailable }
        return matches[0]
    }

    private static func standard<N: ComposerNode>(_ dock: N, remaining: inout Int) -> ChatSignal {
        // A composer row has an editor, an attachment menu, and a short list
        // of shell buttons in that order. Never ask the editor for any value.
        func isEditor(_ node: N, _ depth: Int) -> Bool {
            guard depth > 0, remaining > 0 else { return false }
            remaining -= 1
            if node.role == "AXTextArea" {
                return node.classes.contains("tiptap") && node.classes.contains("ProseMirror")
            }
            guard node.role == "AXGroup", let first = node.children.first else { return false }
            return isEditor(first, depth - 1)
        }
        func locate(_ group: N, _ depth: Int) -> [N]? {
            guard depth > 0, remaining > 0 else { return nil }
            remaining -= 1
            let nodes = group.children
            guard nodes.count <= 10 else { return nil }
            if nodes.count == 3, nodes[2].role == "AXGroup",
               nodes[1].role == "AXGroup", nodes[1].children.first?.role == "AXPopUpButton",
               isEditor(nodes[0], 5) {
                let actions = nodes[2].children
                guard (1...4).contains(actions.count),
                      actions.allSatisfy({ $0.role == "AXButton" && $0.classes.contains("shell-button") })
                else { return nil }
                return actions
            }
            for child in nodes.reversed() where child.role == "AXGroup" && !child.classes.contains("sr-only") {
                if let actions = locate(child, depth - 1) { return actions }
            }
            return nil
        }
        guard let actions = locate(dock, 5) else { return .unavailable }
        let statuses = actions.map { $0.button(desktopPrompt: false) }.filter { $0 == .ready || $0 == .replying }
        return statuses.count == 1 ? statuses[0] : .unavailable
    }
}

private struct ChatAXNode: ComposerNode {
    let element: AXUIElement
    let deadline: TimeInterval
    private func read(_ key: String) -> CFTypeRef? {
        guard ProcessInfo.processInfo.systemUptime < deadline else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
        return value
    }
    var role: String { read("AXRole") as? String ?? "" }
    var classes: [String] { read("AXDOMClassList") as? [String] ?? [] }
    var children: [Self] {
        let nodes = read("AXChildren") as? [AXUIElement] ?? []
        guard nodes.count <= 16 else { return [] }
        return nodes.map { Self(element: $0, deadline: deadline) }
    }
    var window: Self? {
        guard let windows = read("AXWindows") as? [AXUIElement], windows.count == 1,
              let window = windows.first else { return nil }
        let node = Self(element: window, deadline: deadline)
        return (node.read("AXMinimized") as? Bool) == false ? node : nil
    }
    func button(desktopPrompt: Bool) -> ChatSignal {
        guard (read("AXEnabled") as? Bool) == true,
              let action = read("AXDescription") as? String else { return .unavailable }
        return ChatSignal.button(action, enabled: true, desktopPrompt: desktopPrompt)
    }
}

enum DesktopChat {
    static func current() -> ChatSignal {
        let apps = DesktopPresence.running.filter(\.isFinishedLaunching)
        guard apps.count == 1, let app = apps.first else { return .unavailable }
        guard AXIsProcessTrusted() else { return .needsAccess }
        let pid = app.processIdentifier
        guard pid > 1, CodeIdentity.desktop.matches(pid), !app.isTerminated else { return .unavailable }
        let desktop = AXUIElementCreateApplication(pid)
        // This is a client-side timeout only. No change is made to the target app.
        AXUIElementSetMessagingTimeout(desktop, 0.12)
        let deadline = ProcessInfo.processInfo.systemUptime + 0.45
        let root = ChatAXNode(element: desktop, deadline: deadline)
        guard let window = root.window else { return .unavailable }
        let result = Composer.read(window)
        guard !app.isTerminated, ProcessInfo.processInfo.systemUptime < deadline else { return .unavailable }
        return result
    }
}
