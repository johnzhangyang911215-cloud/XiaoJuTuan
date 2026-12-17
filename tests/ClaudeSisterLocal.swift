import Foundation

private var checks = 0
private func expect(_ ok: @autoclosure () -> Bool, _ why: String) {
    guard ok() else {
        fputs("FAIL  \(why)\n", stderr)
        exit(1)
    }
    checks += 1
}

@main struct SisterLocalCheck {
    static func main() {
        var app = DesktopPresence.missing
        var reads = 0
        var feed = SisterFeed {
            reads += 1
            return app
        }
        feed.follow(at: 0)
        expect(feed.application == .missing && feed.task == .unknown, "no open application is not a task result")
        expect(feed.poseState != .done && feed.demo == nil, "no simulated completion on launch")
        app = .starting
        for i in 0...15 { feed.advance(to: Double(i) / 20) }
        expect(reads == 1, "no app poll from each frame")
        feed.advance(to: 2)
        expect(feed.application == .starting && feed.task == .unknown, "launching is not task execution")
        app = .open
        feed.advance(to: 4)
        expect(feed.application == .open && feed.poseState == .idle, "open app has a neutral expression")
        expect(feed.task == .unknown, "open is not proof of an idle task")
        for i in 0..<100 { feed.advance(to: 4 + Double(i) / 20) }
        expect(feed.poseSince == 4 && reads <= 8, "do not restart a neutral animation while polling")
        for scene in SisterState.allCases {
            feed.rehearse(scene, at: 12)
            expect(feed.application == nil && feed.task == scene && feed.demo != nil, "explicit demo of \(scene)")
            let before = reads
            feed.advance(to: 13.5)
            expect(reads == before, "do not poll the app during a demo")
            feed.follow(at: 14)
            expect(
                feed.task == .unknown && feed.application == .open && feed.demo == nil, "discard demo data \(scene)")
            expect(Pose(feed.poseState, at: 1.6).check == 0, "no green check carried into live presence")
        }
        app = .missing
        feed.advance(to: 17)
        expect(feed.application == .missing && feed.task == .unknown, "process exit cannot finish a turn")
        feed.rehearse(nil, at: 20)
        for i in 1...779 { feed.advance(to: 20 + Double(i) / 20) }
        expect(feed.demo != nil && feed.application == nil, "automatic demo remains synthetic")
        app = .open
        feed.advance(to: 59)
        expect(
            feed.demo == nil && feed.application == .open && feed.task == .unknown, "tour returns to actual status")
        feed.rehearse(.done, at: 61)
        app = .missing
        feed.follow(at: 61.1)
        expect(feed.task == .unknown && feed.poseState != .done, "exit and mode switch remove the demo tick")
        print("\(checks) local presence and isolation checks passed")
        let prior = checks
        let zero = HostUsage.Ticks(user: 0, system: 0, idle: 0, nice: 0)
        expect(zero.usage(since: zero) == nil, "no elapsed CPU ticks is unknown")
        expect(HostUsage.Ticks(user: 0, system: 0, idle: 12, nice: 0).usage(since: zero) == 0, "idle CPU")
        expect(HostUsage.Ticks(user: 5, system: 2, idle: 0, nice: 1).usage(since: zero) == 100, "busy CPU")
        let wrap = HostUsage.Ticks(user: .max, system: .max, idle: .max - 2, nice: .max)
        expect(zero.usage(since: wrap) == 50, "independent 32-bit counter rollover")
        expect(HostUsage.Ticks(user: 1, system: 0, idle: 2, nice: 0).usage(since: zero) == 33, "round CPU")
        func ram(_ anonymous: Int64, _ purgeable: Int64, _ pages: Int64) -> Int? {
            HostUsage.memory(anonymous: anonymous, wired: 10, compressed: 5, purgeable: purgeable, pages: pages)
        }
        expect(ram(70, 5, 100) == 80, "exclude purgeable pages")
        expect(ram(0, 12, 100) == 15, "retain wired and compressor pages")
        expect(ram(45, 0, 0) == nil, "unknown total memory")
        expect(ram(99, 1, 100) == 100, "bound inconsistent memory counters")
        var host = HostUsage()
        let disabled = host.read(enabled: false, now: 1)
        expect(disabled.cpu == nil && disabled.ram == nil, "no readings while disabled")
        print("\(checks - prior) CPU and memory checks passed")
    }
}
