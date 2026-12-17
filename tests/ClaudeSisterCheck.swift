import Foundation

private var checks = 0
func check(_ test: @autoclosure () -> Bool, _ message: String) {
    if !test() {
        fputs("FAIL  \(message)\n", stderr)
        exit(1)
    }
    checks += 1
}

@main struct SisterCheck {
    static func main() {
        func sample(_ state: SisterState, _ at: Double, _ turn: UInt64? = 1) -> SisterSample {
            SisterSample(state: state, turn: turn, observedAt: at)
        }
        var logic = SisterLogic()
        check(logic.state == .unknown, "startup without a source")
        logic.update(sample(.done, 0), at: 0)
        check(logic.state == .unknown, "a previous completion cannot light up a new session")
        for (n, state) in [SisterState.idle, .running, .input, .running, .approval, .running, .done].enumerated() {
            let t = Double(n + 1)
            logic.update(sample(state, t, 2), at: t)
            check(logic.state == state, "transition to \(state)")
        }
        logic.update(sample(.done, 8, 2), at: 8)
        check(logic.state == .done && logic.since == 7, "no second check stroke on repeated success")
        logic.update(sample(.offline, 9, nil), at: 9)
        check(logic.state == .offline, "disconnect immediately removes a check")

        for terminal in [SisterState.failed, .interrupted, .offline, .unknown, .idle, .input, .approval] {
            var x = SisterLogic()
            x.update(sample(.running, 1), at: 1)
            x.update(sample(terminal, 2), at: 2)
            check(x.state == terminal, "do not replace \(terminal) with success")
            x.update(sample(.done, 3), at: 3)
            check(x.state != .done, "late success after \(terminal)")
            x.update(sample(.running, 4, 2), at: 4)
            x.update(sample(.done, 5, 2), at: 5)
            check(x.state == .done, "a clean new turn can finish after \(terminal)")
        }
        for invalid: SisterSample? in [
            nil, sample(.done, 10, nil), sample(.done, 10, 99), sample(.done, 8),
            sample(.done, 11), sample(.done, .nan), sample(.done, -.infinity),
        ] {
            var x = SisterLogic()
            x.update(sample(.running, 9), at: 9)
            x.update(invalid, at: 10)
            check(x.state == .unknown, "missing, uncorrelated or invalid samples are inconclusive")
        }
        var lost = SisterLogic()
        lost.update(sample(.running, 1), at: 1)
        lost.update(sample(.running, 1), at: 10)
        check(lost.state == .offline, "silence expires the last active observation")
        lost.update(sample(.done, 11), at: 11)
        check(lost.state != .done, "no reconnect from a cached success")
        lost.update(sample(.running, 12, 3), at: 12)
        lost.update(sample(.done, 40, 3), at: 40)
        check(lost.state != .done, "no uninterrupted work across a sampling gap")
        lost.update(sample(.running, 41, 4), at: 41)
        lost.update(sample(.failed, 42, 4), at: 42)
        lost.update(sample(.running, 43, 4), at: 43)
        lost.update(sample(.done, 44, 4), at: 44)
        check(lost.state != .done, "failure closes its attempt even on repeated traffic")
        var reorder = SisterLogic()
        reorder.update(sample(.running, 1, 8), at: 1)
        reorder.update(sample(.running, 2, 7), at: 2)
        reorder.update(sample(.done, 3, 7), at: 3)
        check(reorder.state != .done, "old turn replayed with newer timestamps")
        playback()
        print("\(checks) Claude sister checks passed")
    }

    static func playback() {
        var player = Rehearsal()
        for (i, state) in SisterState.allCases.enumerated() {
            let t = Double(10 * i)
            player.choose(state, at: t)
            player.advance(to: t + 0.8)
            check(player.logic.state == state, "manual preview of \(state) with fake observations")
            check(player.logic.since == t, "steady readings should not restart \(state)")
        }
        player.choose(.approval, at: 95)
        for t in 96...140 { player.advance(to: Double(t)) }
        check(player.logic.state == .approval, "manual review remains a reminder")
        player.choose(nil, at: 200)
        var seen = [SisterState]()
        for frame in 0...900 {
            player.advance(to: 200 + Double(frame) / 20)
            let state = player.logic.state
            if state != seen.last { seen.append(state) }
        }
        check(
            seen == [
                .running, .input, .running, .approval, .running, .done, .idle,
                .running, .failed, .running, .interrupted, .running, .offline, .unknown, .idle,
            ],
            "only one successful attempt in the whole tour")
        check(player.choice == .idle, "a single tour parks at idle")
        player.choose(nil, at: 250)
        player.choose(.offline, at: 252)
        player.advance(to: 268)
        check(player.logic.state == .offline, "manual scene cancels the tour")
        let done = Pose(.done, at: 1.6)
        check(Pose(.done, at: 0).check == 0 && done.check == 1, "single progressive check")
        check(Pose(.done, at: 3.8).check == 1, "no replay after writing")
        for state in SisterState.allCases where state != .done {
            check(Pose(state, at: 1.2).check == 0, "no check for \(state)")
        }
        for state in [SisterState.approval, .input] {
            check(Pose(state, at: 0).lookY > Pose(state, at: 0.65).lookY, "eyes lift for \(state)")
            let first = Pose(state, at: 0.25)
            let settled = Pose(state, at: 1)
            check(first.lookY < 0 && first.hug < 0.1, "the gaze moves before the grip for \(state)")
            check(settled.hug > 0.9 && settled.lift == 1, "look up then hug for \(state)")
        }
        check(
            abs(Pose(.running, at: 3.799).lookX - Pose(.running, at: 3.801).lookX) < 0.2,
            "no gaze jump on a repeated page")
        check(Pose(.idle, at: 3).hug > 0.9 && Pose(.idle, at: 4.5).hug == 0, "idle hug releases")
        let nods = (0...180).map { Pose(.done, at: Double($0) / 20) }
        check(nods.allSatisfy { $0.check == 1 || $0.nod == 0 }, "finish writing before acknowledging")
        check(
            nods.contains { $0.nod > 0.9 } && nods.suffix(140).allSatisfy { $0.nod == 0 },
            "acknowledge once with a small nod")
        for state in SisterState.allCases where state != .done {
            check(Pose(state, at: 1.5).nod == 0, "no approval or error nod for \(state)")
        }
        let turns = (0...80).map { Pose(.running, at: Double($0) / 20).page }
        check(
            turns.contains { $0 > 0.1 && $0 < 0.45 } && turns.contains { $0 > 0.55 && $0 < 0.95 },
            "one leaf crosses the spine")
        for state in SisterState.allCases {
            check(
                Pose(state, at: 0, still: true) == Pose(state, at: 9, still: true),
                "reduce motion is stable for \(state)")
        }
        check(Pose(.done, at: 0, still: true).check == 1, "reduced motion preserves the outcome")
        for state in SisterState.allCases {
            check(Pose.frameRate(state, at: 1.3, still: true) == 2, "reduced motion only polls the rehearsal")
        }
        check(
            Pose.frameRate(.running, at: 1.5) == 20 && Pose.frameRate(.running, at: 2.9) < 20,
            "keep page turns smooth and slow down between them")
        check(
            Pose.frameRate(.done, at: 1.4) == 20 && Pose.frameRate(.done, at: 2.5) <= 10,
            "slow down after the final nod")
        check(
            Pose.frameRate(.idle, at: 3.48) == 20 && Pose.frameRate(.idle, at: 1.3) <= 10,
            "keep short blinks visible")
        check(
            Pose.frameRate(.approval, at: 0.3) == 20 && Pose.frameRate(.approval, at: 1.12) <= 12,
            "full frame rate for gaze and hug")
        check(Pose.frameRate(.offline, at: 3.5) <= 6, "closed eyes do not need blink frames")
    }
}
