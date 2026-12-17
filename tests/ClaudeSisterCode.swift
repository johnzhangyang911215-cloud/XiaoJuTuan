import Foundation

private var checks = 0
private func expect(_ ok: @autoclosure () -> Bool, _ message: String) {
    guard ok() else {
        fputs("FAIL  \(message)\n", stderr)
        exit(1)
    }
    checks += 1
}

@main struct CodeChecks {
    static func main() throws {
        let now = 1_800_000_000.0
        let worker = CodeWorker(pid: 1234, started: now - 12)
        let base: [String: Any] = [
            "pid": 1234, "startedAt": Int64((now - 11) * 1000), "kind": "interactive",
            "status": "busy", "entrypoint": "claude-desktop", "hostSessionId": "local_example",
            "ignored": ["status": "idle", "waitingFor": "permission prompt"],
        ]
        func json(_ fields: [String: Any] = [:], remove: String? = nil) -> Data {
            var values = base.merging(fields) { _, value in value }
            if let key = remove { values.removeValue(forKey: key) }
            return try! JSONSerialization.data(withJSONObject: values)
        }
        func signal(_ fields: [String: Any] = [:], remove: String? = nil, age: Double = 0) -> CodeSignal {
            CodeSignal.decode(json(fields, remove: remove), worker: worker, modified: now - age, now: now)
        }
        expect(signal() == .busy, "interactive session actively processing")
        expect(signal(remove: "hostSessionId") == .busy, "older Desktop record without a host ID")
        expect(signal(["status": "idle"]) == .idle, "idle is neither a completion nor a failure")
        for (reason, expected): (String, CodeSignal) in [
            ("input needed", .input), ("permission prompt", .approval), ("dialog open", .otherWait),
            ("sandbox request", .otherWait), ("worker request", .otherWait), ("new prompt", .otherWait),
        ] {
            expect(signal(["status": "waiting", "waitingFor": reason]) == expected, reason)
        }
        expect(signal(["status": "waiting"]) == .otherWait, "no guess about type of wait")
        for key in ["pid", "startedAt", "status", "entrypoint", "kind"] {
            expect(signal(remove: key) == .invalid, "missing \(key)")
        }
        for invalid: [String: Any] in [
            ["pid": 1235], ["pid": "1234"], ["status": "done"], ["status": "failed"],
            ["status": "running"], ["waitingFor": "permission prompt"], ["kind": "background"],
            ["kind": "unknown"], ["startedAt": 0], ["startedAt": Int64((now + 10) * 1000)],
            ["state": "failed"], ["state": "done", "status": "idle"], ["state": "stopped"],
            ["status": "waiting", "waitingFor": 7],
            ["entrypoint": "cli"], ["entrypoint": "sdk-cli"], ["entrypoint": "claude-vscode"],
            ["hostSessionId": "remote_example"], ["hostSessionId": ""],
        ] {
            expect(signal(invalid) == .invalid, "reject contradictory or invalid metadata \(invalid.keys)")
        }
        expect(signal(age: -20) == .invalid, "future file")
        expect(signal(age: 15) == .invalid, "file older than process")
        let old = CodeWorker(pid: 1234, started: now - 3600)
        let oldJSON = json(["startedAt": Int64((old.started + 1) * 1000)])
        expect(CodeSignal.decode(oldJSON, worker: old, modified: now - 601, now: now) == .stale, "stale file")
        func longLived(_ fields: [String: Any], age: Double) -> CodeSignal {
            let bytes = json(fields.merging(["startedAt": Int64((old.started + 1) * 1000)]) { _, v in v })
            return CodeSignal.decode(bytes, worker: old, modified: now - age, now: now)
        }
        let lastIdle = longLived(["status": "idle"], age: 360)
        expect(lastIdle == .lastIdle && lastIdle.task == .unknown, "old idle still proves a source, not current progress")
        expect(!CodeSignal.reported.contains(lastIdle), "do not count an old record as a new idle update")
        expect(longLived(["status": "idle"], age: 299.99) == .idle, "idle within the freshness window")
        expect(longLived(["status": "idle"], age: 300) == lastIdle, "exactly five minutes is historical")
        expect(longLived(["status": "waiting", "waitingFor": "permission prompt"], age: 300) == .stale, "no old prompts")
        expect(longLived(["status": "idle", "waitingFor": "permission prompt"], age: 300) == .invalid, "contradictory stale record")
        expect(longLived(["status": "idle", "entrypoint": "cli"], age: 300) == .invalid, "never accept old terminal idle")
        expect(longLived(["status": "idle", "state": "failed"], age: 300) == .invalid, "never accept a hidden failure")
        expect(CodeSignal.combine([lastIdle, .idle]) == .idle, "fresh idle takes precedence")
        expect(CodeSignal.combine([.busy, lastIdle]) == .busy, "busy overrides historical idle")
        expect(CodeSignal.combine([lastIdle, .stale]) == .stale, "do not cover an expired active task")
        expect(CodeSignal.decode(oldJSON, worker: old, modified: now - 1, now: now) == .busy, "long active session")
        expect(CodeSignal.decode(Data("{".utf8), worker: worker, modified: now, now: now) == .invalid, "partial file")
        expect(CodeSignal.combine([]) == .noSession, "no desktop code workers")
        expect(CodeSignal.combine([.idle, .invalid]) == .invalid, "do not announce idle with invalid peers")
        expect(CodeSignal.combine([.idle, .stale]) == .stale, "no idle when a worker has an old observation")
        expect(CodeSignal.combine([.busy, .idle, .input]) == .input, "input has priority over busy")
        expect(CodeSignal.combine([.input, .approval, .busy, .stale]) == .approval, "approval has highest priority")
        for value in CodeSignal.allCases {
            expect(value.task != .done && Pose(value.task, at: 1.5).check == 0, "no implicit completion")
            expect(CodeSignal.combine([value]) == value, "single worker")
        }
        let review = Pose(.unknown, at: 1.45, review: true)
        expect(review.state == .unknown && review.waiting && !review.quiet, "an unclassified wait looks attentive")
        expect(review.lift > 0.9 && review.lookY < 0 && review.check == 0, "a neutral glance up without a check")
        expect(!Pose(.unknown, at: 1.45).waiting, "no attention prompt for missing data")

        let fm = FileManager.default
        let home = fm.temporaryDirectory.appendingPathComponent("sister-fixture-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: home) }
        let config = home.appendingPathComponent(".claude")
        let root = config.appendingPathComponent("sessions")
        let file = root.appendingPathComponent("1234.json")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        func read() -> CodeSignal { CodeRegistry.read(home: home, worker: worker, now: now) }
        func write(_ data: Data) throws {
            try data.write(to: file, options: .atomic)
            try fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: now - 1)], ofItemAtPath: file.path)
        }
        expect(read() == .unreported, "worker with no metadata")
        try write(json())
        expect(read() == .busy, "valid file")
        try write(json(["status": "waiting", "waitingFor": "permission prompt"]))
        expect(read() == .approval, "reread atomic replacement")
        try write(Data(repeating: 32, count: 65537))
        expect(read() == .invalid, "oversized record")
        try write(Data())
        expect(read() == .invalid, "empty file")
        try write(json())
        let target = home.appendingPathComponent("fake.json")
        try fm.moveItem(at: file, to: target)
        try fm.createSymbolicLink(at: file, withDestinationURL: target)
        expect(read() == .invalid, "never follow a symlink to a file")
        try fm.removeItem(at: file)
        try fm.linkItem(at: target, to: file)
        expect(read() == .invalid, "hard link")
        try fm.removeItem(at: file)
        try fm.createDirectory(at: file, withIntermediateDirectories: false)
        expect(read() == .invalid, "directory in place of file")
        try fm.removeItem(at: file)
        try write(json())
        let alternate = home.appendingPathComponent("alternate")
        try fm.moveItem(at: root, to: alternate)
        try fm.createSymbolicLink(at: root, withDestinationURL: alternate)
        expect(read() == .invalid, "symlinked sessions directory")
        try fm.removeItem(at: root)
        try fm.moveItem(at: alternate, to: root)
        let alternateConfig = home.appendingPathComponent("altconfig")
        try fm.moveItem(at: config, to: alternateConfig)
        try fm.createSymbolicLink(at: config, withDestinationURL: alternateConfig)
        expect(read() == .invalid, "symlinked config directory")

        var app = DesktopPresence.missing
        var live = CodeSignal.busy
        var polls = 0
        var feed = SisterFeed(readCode: { polls += 1; return live }, readDesktop: { app })
        feed.follow(at: 1)
        expect(polls == 0 && feed.code == nil && feed.task == .unknown, "no worker reads while closed")
        app = .starting
        feed.advance(to: 3)
        expect(polls == 0 && feed.code == nil, "no worker reads during launch")
        app = .open
        feed.advance(to: 5)
        expect(polls == 1 && feed.poseSince == 5 && feed.task == .running, "live reading")
        for i in 1...60 { feed.advance(to: 5 + Double(i) / 20) }
        expect(polls == 3 && feed.poseSince == 5, "sampling does not restart the page turn")
        var t = 10.0
        for next in [CodeSignal.approval, .input, .busy, .idle, .busy, .stale, .noSession, .invalid] {
            live = next
            feed.advance(to: t)
            expect(feed.code == next && feed.task == next.task && feed.poseSince == t, "fresh \(next)")
            expect(Pose(feed.poseState, at: 2).check == 0, "no check on a task boundary or lost update")
            t += 2
        }
        let before = polls
        expect(feed.seen == [.busy, .approval, .input, .idle], "only verified values count toward source diagnostics")
        feed.follow(at: 27, trackCode: false)
        expect(feed.seen.isEmpty, "app-only mode forgets previously seen categories")
        feed.advance(to: 30)
        expect(polls == before && feed.code == nil && !feed.tracksCode, "app-only skips Code")
        feed.rehearse(nil, at: 31)
        feed.advance(to: 70)
        expect(polls == before && !feed.tracksCode, "tour restores app-only preference")
        live = .approval
        feed.follow(at: 71, trackCode: true)
        expect(feed.task == .approval, "re-enable immediately")
        expect(feed.seen == [.approval], "re-enabled detection starts fresh")
        feed.rehearse(.done, at: 72)
        feed.advance(to: 74)
        expect(polls == before + 1 && feed.code == nil && feed.task == .done, "demo isolates code")
        live = .noSession
        feed.follow(at: 75)
        expect(feed.task == .unknown && feed.poseState == .idle && feed.code == .noSession, "clear synthetic tick")
        expect(feed.seen == [.approval], "a tour and no-session status never enter verified history")
        app = .missing
        feed.advance(to: 77)
        expect(feed.task == .unknown && feed.code == nil && polls == before + 2, "close discards signal")
        app = .open
        live = lastIdle
        feed.follow(at: 80, trackCode: false)
        feed.follow(at: 81, trackCode: true)
        expect(feed.poseState == .idle && feed.task == .unknown && feed.seen.isEmpty, "rest without stale task claims")
        live = .busy
        feed.advance(to: 83)
        expect(feed.task == .running && feed.seen == [.busy], "active update after long idle")
        live = .idle
        feed.advance(to: 85)
        expect(feed.task == .idle && feed.seen == [.busy, .idle], "new idle without a completion")
        live = lastIdle
        feed.advance(to: 400)
        expect(feed.task == .unknown && feed.poseState == .idle && feed.seen == [.busy, .idle], "freshness ages out")
        live = .noSession
        feed.advance(to: 402)
        expect(feed.code == .noSession && feed.task == .unknown && feed.poseState != .done, "drop on process exit")
        print("\(checks) Code registry, prompt, safety and mode checks passed")
    }
}
