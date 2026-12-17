import Foundation

// No transcript or editable text fields exist in this fixture. The only readable
// label is an action under the right-hand end of a verified composer.
private final class Node: ComposerNode {
    let role: String
    let classes: [String]
    let children: [Node]
    let signal: ChatSignal
    var reads = 0
    init(_ name: String = "", _ kids: [Node] = [], role: String = "AXGroup", signal: ChatSignal = .unavailable) {
        self.role = role
        classes = name.split(separator: " ").map(String.init)
        children = kids
        self.signal = signal
    }
    func button(desktopPrompt: Bool) -> ChatSignal {
        reads += 1
        return signal
    }
}

@main struct ComposerCheck {
    static func main() {
        func check(_ pass: Bool, _ reason: String) {
            if !pass { fputs("FAIL  \(reason)\n", stderr); exit(1) }
        }
        let stop = Node("cds-btn", role: "AXButton", signal: .replying)
        let send = Node("cds-btn", role: "AXButton", signal: .ready)
        let other = Node("cds-btn", role: "AXButton")
        let trap = Node("cds-btn", role: "AXButton", signal: .replying)
        func composer(_ buttons: [Node], input: Bool = true, tail: String = "cds-composer-trailing") -> Node {
            let edit = Node(input ? "epitaxy-prompt-input" : "unknown", [Node("", [trap], role: "AXTextArea")])
            let controls = Node(tail, [Node("contents", [Node("cds-btn", role: "AXCheckBox")]), Node("", buttons)])
            let row = Node("", [Node("", [edit]), Node("cds-composer-leading", [trap]), controls])
            return Node("epitaxy-prompt", [Node("sr-only", [trap]), Node("rounded-composer", [row])])
        }
        func tree(_ prompt: Node, primary: Bool = true, mode: String = "epitaxy-root", column: String = "code-column-measure shrink-0") -> Node {
            let history = Node("epitaxy-root", [composer([trap])])
            let wrapper = Node("", [history, Node("sr-only", [trap]), Node(column, [Node("", [prompt])])])
            let pane = Node(primary ? "dframe-pane-primary" : "dframe-pane-secondary", [Node(mode, [wrapper])])
            let layout = Node("dframe-root", [Node("dframe-sidebar", [trap]), Node("dframe-content", [pane])])
            let page = Node("", [layout], role: "AXWebArea")
            return Node("", [Node("", [page], role: "AXScrollArea")], role: "AXWindow")
        }
        check(Composer.read(tree(composer([stop]))) == .unavailable, "project Stop has not been validated in a real session")
        check(Composer.read(tree(composer([send]))) == .unavailable, "a project is not proof of a normal Chat")
        check(Composer.read(tree(composer([stop])), allowProject: true) == .replying, "project fixture only")
        check(Composer.read(tree(composer([send])), allowProject: true) == .ready, "project voice or send control")
        check(Composer.read(tree(composer([other]))) == .unavailable, "unrecognized action fails closed")
        check(Composer.read(tree(composer([send,stop])), allowProject: true) == .unavailable, "ambiguous controls")
        check(Composer.read(tree(composer([trap]), primary: false)) == .unavailable, "secondary pane")
        check(Composer.read(tree(composer([trap]), mode: "code-root")) == .unavailable, "Code mode")
        check(Composer.read(tree(composer([trap]), mode: "cowork-root")) == .unavailable, "Cowork mode")
        check(Composer.read(tree(composer([trap]), column: "code-column-measure"), allowProject: true) == .unavailable, "not the composer footer")
        check(Composer.read(tree(composer([trap], input: false)), allowProject: true) == .unavailable, "unknown editor family")
        check(Composer.read(tree(composer([trap], tail: "unrelated")), allowProject: true) == .unavailable, "not the trailing controls")
        check(Composer.read(tree(Node("epitaxy-prompt", [trap]))) == .unavailable, "missing composer shape")
        check(Composer.read(tree(composer([trap])), budget: 2) == .unavailable, "limit the traversal")
        check(trap.reads == 0, "never request a button name outside a validated composer")
        func standard(_ button: Node, edit: Bool = true, dock: String = "low-window-card-dock",
                      titleRow: Bool = false) -> Node {
            let editor = Node("", [Node("", [Node(edit ? "tiptap ProseMirror" : "other", [trap], role: "AXTextArea")])])
            let dictation = Node("shell-button", role: "AXButton", signal: ChatSignal.button("口述輸入", enabled: true))
            let row = Node("", [editor, Node("", [Node("shell-button", role: "AXPopUpButton")]), Node("", [dictation, button])])
            let footer = Node(dock, [Node("sr-only", [trap]), Node("", [Node("", [row])])])
            let title = Node(titleRow ? "shell-title-row" : "", [trap])
            let primary = Node("dframe-pane-primary", [Node("", [title, footer])])
            return Node("", [Node("", [Node("dframe-content", [primary])], role: "AXWebArea")], role: "AXWindow")
        }
        let classic = Node("shell-button", role: "AXButton", signal: .replying)
        check(Composer.read(standard(classic)) == .replying, "standard Chat stop response in the shell composer")
        check(Composer.read(standard(classic, edit: false)) == .unavailable, "unrecognized Chat editor")
        check(Composer.read(standard(classic, dock: "other")) == .unavailable, "unrecognized Chat footer")
        check(trap.reads == 0 && classic.reads == 1, "only read the action in the correct composer")
        let banner = "[--composer-banners-h:calc(var(--composer-banners-host-h,0px)_+_var(--composer-banners-composer-h,0px))]"
        let voice = Node("shell-button", role: "AXButton", signal: .ready)
        check(Composer.read(standard(voice, dock: banner)) == .unavailable, "a banner alone is insufficient")
        check(Composer.read(standard(voice, dock: "other", titleRow: true)) == .unavailable, "a heading alone is insufficient")
        check(Composer.read(standard(voice, edit: false, dock: banner, titleRow: true)) == .unavailable, "require the same editor")
        check(voice.reads == 0 && trap.reads == 0, "never read unverified button names")
        let alternate = standard(voice, dock: banner, titleRow: true)
        check(Composer.read(alternate) == .ready, "alternate desktop Chat layout can report readiness")
        check(Composer.read(standard(classic, dock: banner, titleRow: true)) == .unavailable,
              "only the verified reply layout can start a page turn")
        check(Composer.read(alternate, budget: 4) == .unavailable && trap.reads == 0 && voice.reads == 1,
              "alternate layout respects the shared budget")
        var feed = SisterFeed(readCode: { .lastIdle }, readDesktop: { .open })
        feed.follow(at: 0, trackChat: true)
        for (time, label, expected) in [(0.3, "使用語音模式", SisterState.idle), (1.0, "停止回應", .running),
                                         (1.7, "停止回應", .running), (2.4, "使用語音模式", .idle)] {
            let action = Node("shell-button", role: "AXButton", signal: ChatSignal.button(label, enabled: true))
            feed.reportChat(Composer.read(standard(action)), at: time)
            check(feed.poseState == expected && feed.task != .done, "replay validated Traditional Chinese Chat controls")
        }
        if CommandLine.arguments.contains("--local") {
            let live = DesktopChat.current()
            print("Local Chat control category: \(live)")
            check(live == .ready || live == .replying, "a real identifiable desktop Chat composer is required")
        }
        print("PASS  Chat UI scoping, unknown layouts and bounded reads")
    }
}
