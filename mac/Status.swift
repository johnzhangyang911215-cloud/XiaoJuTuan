// Mac-only task model. App launch and exit belong to DesktopPresence, never to a turn.
enum SisterState: String, CaseIterable {
    case idle, running, input, approval, done, failed, interrupted, offline, unknown
}

// Source-local turn numbers increase on every new attempt. No text or paths.
struct SisterSample {
    let state: SisterState
    let turn: UInt64?
    let observedAt: Double
}

protocol SisterStatusSource {
    /// Supply a fresh observation on the same monotonic clock. No control channel.
    func read(at now: Double) -> SisterSample?
}

struct SisterLogic {
    private(set) var state = SisterState.unknown
    private(set) var since = 0.0
    private var last: Double?
    private var turn: UInt64?
    private var closedThrough: UInt64 = 0
    private let timeout = 5.0

    init(at now: Double = 0) { since = now }

    mutating func update(_ sample: SisterSample?, at now: Double) {
        guard let s = sample, now.isFinite, s.observedAt.isFinite,
              s.observedAt <= now, s.observedAt >= (last ?? 0) else {
            show(.unknown, at: now)
            return
        }
        let gap = last.map { s.observedAt - $0 >= timeout } ?? false
        last = s.observedAt
        guard now - s.observedAt < timeout else {
            show(.offline, at: now)
            return
        }
        switch s.state {
        case .idle, .failed, .interrupted, .offline, .unknown:
            if s.state == .failed || s.state == .interrupted {
                closedThrough = max(closedThrough, s.turn ?? 0)
            }
            show(s.state, at: now)
        case .running, .input, .approval:
            guard let id = s.turn, id > closedThrough, id >= (turn ?? 0) else {
                show(.unknown, at: now)
                return
            }
            show(s.state, at: now, turn: id)
        case .done:
            // No signal, elapsed time, tool return or disappearance implies success.
            // A pending prompt must go back to working before it can finish.
            guard !gap, let id = s.turn, turn == id, state == .running || state == .done else {
                show(.unknown, at: now)
                return
            }
            closedThrough = max(closedThrough, id)
            show(.done, at: now, turn: id)
        }
    }

    private mutating func show(_ next: SisterState, at now: Double, turn id: UInt64? = nil) {
        if let old = turn, old != id { closedThrough = max(closedThrough, old) }
        if next != state || turn != id { since = now.isFinite ? now : 0 }
        turn = id
        state = next
    }
}
