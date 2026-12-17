// The application lifecycle and the state of a task are independent.
// A running desktop app gives us no evidence about sign-in, network, or a task.
enum DesktopPresence: CaseIterable {
    case missing, starting, open

    var title: String {
        switch self {
        case .missing: return localized("未检测到", "Not found")
        case .starting: return localized("启动中", "Starting")
        case .open: return localized("已打开", "Open")
        }
    }

    func summary(_ signal: CodeSignal?, trackCode: Bool) -> String {
        let detail = signal.map { "Code " + $0.title } ?? (trackCode ? localized("等待本机 Code", "Waiting for Code") : localized("任务检测已关", "Tracking off"))
        return "Claude " + title + " · " + detail
    }
}

struct SisterFeed {
    private let readDesktop: () -> DesktopPresence
    private let readCode: () -> CodeSignal
    private var nextPoll: Double = 0
    private var changedAt: Double = 0
    private(set) var application: DesktopPresence?
    private(set) var tracksCode = true
    private(set) var code: CodeSignal?
    private(set) var tracksChat = false
    private(set) var chat: ChatSignal?
    private var lastChatAt: Double?
    private(set) var seenChat: Set<ChatSignal> = []
    // Ephemeral diagnostic flags. No events, time history or session identities.
    private(set) var seen: Set<CodeSignal> = []
    private(set) var demo: Rehearsal?

    init(readCode: @escaping () -> CodeSignal = { .noSession }, readDesktop: @escaping () -> DesktopPresence) {
        self.readDesktop = readDesktop
        self.readCode = readCode
    }

    // The pet can breathe while the task status is unknown. Never feed the app's
    // lifecycle or host counters into SisterLogic as a synthetic task observation.
    var chatInFront: Bool { chat?.hasPriority(over: code) == true }
    var task: SisterState {
        if let demo { return demo.logic.state }
        if chatInFront && chat == .replying { return .running }
        return code?.task ?? .unknown
    }
    var poseState: SisterState {
        if chatInFront { return chat == .replying ? .running : .idle }
        if application == .open && (code == nil || code == .noSession || code == .lastIdle) { return .idle }
        return task
    }
    var poseSince: Double { demo?.logic.since ?? changedAt }

    mutating func follow(at now: Double, trackCode: Bool? = nil, trackChat: Bool? = nil) {
        demo = nil
        application = nil
        chat = nil
        lastChatAt = nil
        if let trackCode { tracksCode = trackCode }
        tracksChat = tracksCode && (trackChat ?? tracksChat)
        if !tracksChat { seenChat.removeAll() }
        if !tracksCode { seen.removeAll() }
        refresh(at: now)
    }

    mutating func reportChat(_ signal: ChatSignal, at now: Double) {
        guard tracksChat, application == .open, demo == nil, now.isFinite, now >= (lastChatAt ?? 0) else { return }
        let previous = poseState
        chat = signal
        lastChatAt = now
        if signal == .ready || signal == .replying { seenChat.insert(signal) }
        if poseState != previous { changedAt = now }
    }

    mutating func rehearse(_ scene: SisterState?, at now: Double) {
        application = nil
        code = nil
        chat = nil
        lastChatAt = nil
        var rehearsal = Rehearsal()
        rehearsal.choose(scene, at: now)
        demo = rehearsal
    }

    mutating func advance(to now: Double) {
        if let lastChatAt, now - lastChatAt >= 2, chat == .ready || chat == .replying {
            reportChat(.unavailable, at: now)
        }
        if var rehearsal = demo {
            let touring = rehearsal.choice == nil
            rehearsal.advance(to: now)
            if touring && rehearsal.choice != nil {
                follow(at: now)
            } else {
                demo = rehearsal
            }
        } else if now >= nextPoll {
            refresh(at: now)
        }
    }

    private mutating func refresh(at now: Double) {
        let next = readDesktop()
        let signal = next == .open && tracksCode ? readCode() : nil
        if let signal, CodeSignal.reported.contains(signal) { seen.insert(signal) }
        let previous = poseState
        let changed = next != application || signal != code
        if next != .open {
            chat = nil
            lastChatAt = nil
        }
        application = next
        code = signal
        if changed && (chat != .replying || poseState != previous) { changedAt = now }
        nextPoll = now + 1.5
    }
}
