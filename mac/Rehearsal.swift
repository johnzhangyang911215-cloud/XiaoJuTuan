import Foundation

private struct Fixture: SisterStatusSource {
    var state: SisterState
    var turn: UInt64
    func read(at now: Double) -> SisterSample? {
        SisterSample(state: state, turn: turn, observedAt: now)
    }
}

struct Rehearsal {
    private(set) var logic = SisterLogic()
    private(set) var choice: SisterState? = .running
    private var start = 0.0
    private var fixture = Fixture(state: .running, turn: 1)
    // The first turn visits both prompts. Every subsequent attempt is independent.
    private static let tour: [(start: Double, state: SisterState, turn: UInt64)] = [
        (0, .running, 1), (4, .input, 1), (6.6, .running, 1), (9.8, .approval, 1),
        (12.8, .running, 1), (16, .done, 1), (19, .idle, 1),
        (21, .running, 2), (23.5, .failed, 2), (26, .running, 3),
        (28.5, .interrupted, 3), (31, .running, 4), (33.5, .offline, 4),
        (36, .unknown, 4), (39, .idle, 4),
    ]

    mutating func choose(_ state: SisterState?, at now: Double) {
        start = now
        choice = state
        logic = SisterLogic(at: now)
        fixture = Fixture(state: .running, turn: 1)
        // A manual success scene starts with the matching synthetic running sample.
        if state == .done { logic.update(fixture.read(at: now), at: now) }
        if let state { fixture.state = state }
        advance(to: now)
    }

    mutating func advance(to now: Double) {
        if choice == nil, let step = Self.tour.last(where: { $0.start <= now - start }) {
            fixture = Fixture(state: step.state, turn: step.turn)
            if step.start == Self.tour.last?.start { choice = .idle }
        }
        logic.update(fixture.read(at: now), at: now)
    }
}

func ease(_ t: Double, _ start: Double, _ duration: Double) -> Double {
    let x = min(1, max(0, (t - start) / duration))
    return x * x * (3 - 2 * x)
}

// All joints share one local clock. Repeated status samples never reset a gesture.
struct Pose: Equatable {
    let state: SisterState
    let review: Bool
    let check, page, lookY, lookX, lift, breathe, tilt, blink, pulse, penLift: Double
    let nod, hug: Double
    var waiting: Bool { review || state == .input || state == .approval }
    var openBook: Bool { state == .running || state == .done }
    var quiet: Bool { !review && [.failed, .interrupted, .offline, .unknown].contains(state) }
    var closedEyes: Bool { quiet && state != .failed }

    private static let pagePeriod = 3.8
    private static let blinkPeriod = 5.35

    // Keep the short gestures fluid. Most of a long session only needs breathing frames.
    static func frameRate(_ state: SisterState, at elapsed: Double, still: Bool = false) -> Int {
        if still { return 2 }
        if state == .offline || state == .unknown || state == .interrupted { return 6 }
        if (3.27...3.75).contains(elapsed.truncatingRemainder(dividingBy: blinkPeriod)) { return 20 }
        switch state {
        case .running:
            let phase = elapsed.truncatingRemainder(dividingBy: pagePeriod)
            return (0.82...2.50).contains(phase) ? 20 : 12
        case .done: return elapsed < 2.05 ? 20 : 10
        case .input, .approval: return elapsed < 0.95 ? 20 : 12
        default: return 10
        }
    }

    init(_ state: SisterState, at elapsed: Double, still: Bool = false, review: Bool = false) {
        self.state = state
        self.review = review && state == .unknown
        let t = still ? (state == .done ? 2.1 : 1.65) : max(0, elapsed)
        let phase = t.truncatingRemainder(dividingBy: Self.pagePeriod)
        let blinking = t.truncatingRemainder(dividingBy: Self.blinkPeriod)
        blink = ease(blinking, 3.44, 0.09) - ease(blinking, 3.56, 0.13)
        breathe = sin(t * 1.55)
        page = state == .running ? ease(phase, 0.95, 1.48) : 0
        check = state == .done ? ease(t, 0.32, 0.73) : 0
        penLift = state == .done ? 1 - ease(t, 0, 0.31) + ease(t, 1.06, 0.45) : 0
        let reading = state == .running
        let attention = self.review || state == .input || state == .approval
        let writing = state == .done ? ease(t, 0.12, 0.42) - ease(t, 0.95, 0.42) : 0
        nod = state == .done ? ease(t, 1.17, 0.28) - ease(t, 1.63, 0.35) : 0
        // Eyes lead. Hold the notebook closer only once the gaze has landed.
        let gaze = attention ? ease(t, 0.045, 0.33) : 0
        lift = attention ? ease(t, 0.16, 0.47) : 0
        let idle = t.truncatingRemainder(dividingBy: 9.25)
        let squeeze = ease(idle, 2.04, 0.79) - ease(idle, 3.37, 0.86)
        hug = attention ? ease(t, 0.37, 0.50) : state == .idle ? squeeze : 0
        pulse = attention ? (1 - cos(t * 2.65)) / 2 : 0
        switch self.review ? .input : state {
        case .input, .approval:
            lookX = 7 * gaze
            lookY = 7 - 20 * gaze
        case .running:
            // Scan the open spread, then follow the raised sheet back across it.
            lookX = 6.5 * (1 - 2 * ease(phase, 0, 0.95) + 2 * page)
            lookY = 9 - 3 * sin(page * .pi)
        case .done:
            lookX = 6 * writing
            lookY = 9 * writing + 5 * nod
        case .idle:
            lookX = -3.5 + 3 * sin(t * 0.94)
            lookY = -1
        default:
            lookX = 0
            lookY = 6
        }
        tilt =
            (reading ? -0.045 + 0.05 * sin(page * .pi) : -0.032) + 0.102 * lift
            + 0.009 * breathe + 0.041 * writing
    }
}
