import AppKit

@main struct ProcessChecks {
    static func main() throws {
        var checks = 0
        func expect(_ ok: Bool, _ reason: String) {
            guard ok else { fputs("FAIL  \(reason)\n", stderr); exit(1) }
            checks += 1
        }
        let root = "/Applications/Claude.app"
        let helper = root + "/Contents/Frameworks/Claude Helper (Plugin).app/Contents/MacOS/Claude Helper (Plugin)"
        let base = "/example/Library/Application Support/Claude/claude-code/"
        let embedded = base + "2.1.347/example-build/claude.app/Contents/MacOS/claude"
        func record(_ id: Int32, _ parent: Int32, _ path: String, start: Double = 100) -> CodeProcess {
            CodeProcess(id: id, parent: parent, path: path, started: start)
        }
        let main = record(10, 1, root + "/Contents/MacOS/Claude")
        let child = record(30, 10, embedded)
        let helperProcess = record(20, 10, helper)
        let throughHelper = record(40, 20, embedded)
        var processes: [Int32: CodeProcess] = [10: main, 20: helperProcess, 30: child, 40: throughHelper]
        var signatures: [Int32: CodeIdentity] = [10: .desktop, 20: .helper, 30: .worker, 40: .worker]
        var reads: [Int32] = []
        var change: () -> Void = {}
        let probe = DesktopCode(
            home: URL(fileURLWithPath: "/example"), children: { id in
                processes.values.filter { $0.parent == id }.map(\.id)
            }, process: { processes[$0] }, signed: { signatures[$0] == $1 },
            read: { _, worker, _ in
                reads.append(worker.pid)
                change()
                return worker.pid == 30 ? .busy : .approval
            })
        func observe() -> CodeSignal {
            reads = []
            return probe.read(desktops: [10], now: 120)
        }
        expect(observe() == .approval && reads.sorted() == [30, 40], "direct and helper-launched workers")
        processes[20] = record(20, 10, "/bin/zsh")
        expect(observe() == .busy && reads == [30], "never descend through an unrelated shell")
        processes[20] = helperProcess
        signatures[20] = .worker
        expect(observe() == .busy && reads == [30], "untrusted helper")
        signatures[30] = .desktop
        expect(observe() != .busy && reads.isEmpty, "reject untrusted worker")
        signatures[30] = .worker
        signatures[10] = .helper
        expect(observe() != .busy && reads.isEmpty, "reject spoofed parent")
        signatures[10] = .desktop
        processes[20] = nil
        let fixed = "/example/Library/Application Support/Claude/claude-code-fixed/"
        let workerPath = "/claude.app/Contents/MacOS/claude"
        let launcher = root + "/Contents/Helpers/disclaimer"
        processes[30] = nil
        processes[20] = record(20, 10, launcher)
        signatures[20] = .launcher
        processes[40] = record(40, 20, fixed + "a" + workerPath)
        expect(observe() == .approval && reads == [40], "Desktop launcher and fixed installation")
        signatures[20] = .helper
        expect(observe() != .approval && reads.isEmpty, "wrong signing identity on launcher")
        signatures[20] = .launcher
        processes[20] = record(20, 10, "/other/Claude.app/Contents/Helpers/disclaimer")
        expect(observe() == .noSession && reads.isEmpty, "same helper name outside the parent app")
        processes[20] = record(20, 10, launcher + "-copy")
        expect(observe() == .noSession && reads.isEmpty, "launcher prefix is not a match")
        processes[20] = record(20, 10, launcher)
        signatures[40] = .desktop
        expect(observe() != .approval && reads.isEmpty, "wrong worker signature in fixed installation")
        signatures[40] = .worker
        change = { processes[20] = record(20, 10, launcher, start: 120) }
        expect(observe() != .approval && reads == [40], "discard when launcher changes during read")
        change = {}
        processes[20] = nil
        for path in [
            fixed + ".." + workerPath, fixed + "a/extra" + workerPath, fixed + "arbitrary" + workerPath,
            fixed + "a" + workerPath + "-copy", fixed + "a/other.app/Contents/MacOS/claude",
            "/usr/local/bin/claude", "/example/.local/share/claude/versions/2.1.347",
            "/example/Library/Application Support/Claude/claude-code-elsewhere/2.1/abc/claude.app/Contents/MacOS/claude",
            base + "2.1.347/abc/something/claude.app/Contents/MacOS/claude",
            base + "2.1.347/abc/other.app/Contents/MacOS/claude",
        ] {
            processes[30] = record(30, 10, path)
            expect(observe() == .noSession && reads.isEmpty, "other executable ignored")
        }
        processes[30] = record(30, 99, embedded)
        expect(observe() == .noSession && reads.isEmpty, "orphan or unrelated Code session")
        processes[30] = child
        change = { processes[30] = record(30, 10, embedded, start: 120) }
        expect(observe() != .busy, "discard a sample when the PID changed during read")
        change = { processes[10] = nil }
        expect(observe() != .busy, "discard after desktop exit")
        expect(probe.read(desktops: [], now: 120) == .noSession, "empty desktop list")
        expect(CodeProcess.current(getpid())?.id == getpid(), "query own PID without arguments")
        expect(!CodeIdentity.worker.matches(getpid()), "the test binary cannot impersonate a signed worker")

        // Reproduce the verified launcher layout against temporary metadata.
        // Only the process table and signatures are fixtures. Exercise actual
        // file descriptors, validation, polling, state aggregation and poses.
        let fm = FileManager.default
        let home = fm.temporaryDirectory.appendingPathComponent("sister-local-\(UUID().uuidString)")
        let registry = home.appendingPathComponent(".claude/sessions")
        try fm.createDirectory(at: registry, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: home) }
        let tempFile = registry.appendingPathComponent("40.json")
        let fixedRoot = home.appendingPathComponent("Library/Application Support/Claude/claude-code-fixed").path
        let start = 1_800_000_000.0
        var now = start + 9000
        processes = [10: main, 20: record(20, 10, launcher), 40: record(40, 20, fixedRoot + "/a" + workerPath, start: start)]
        let local = DesktopCode(
            home: home, children: { parent in processes.values.filter { $0.parent == parent }.map(\.id) },
            process: { processes[$0] }, signed: { signatures[$0] == $1 }, read: CodeRegistry.read)
        var feed = SisterFeed(readCode: { local.read(desktops: [10], now: now) }, readDesktop: { .open })
        func publish(_ status: String, _ reason: String? = nil, age: Double = 0, state: String? = nil) throws {
            var fields: [String: Any] = [
                "pid": 40, "startedAt": Int64(start * 1000) + 250, "kind": "interactive",
                "hostSessionId": "local_fixture", "entrypoint": "claude-desktop", "status": status,
            ]
            if let reason { fields["waitingFor"] = reason }
            if let state { fields["state"] = state }
            try JSONSerialization.data(withJSONObject: fields).write(to: tempFile, options: .atomic)
            try fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: now - age)], ofItemAtPath: tempFile.path)
        }
        func step(_ expected: CodeSignal, _ task: SisterState, _ pose: SisterState) {
            now += 1.6
            feed.advance(to: now - start)
            let drawing = Pose(feed.poseState, at: 1.65, review: feed.code == .otherWait)
            expect(feed.code == expected && feed.task == task && drawing.state == pose, "local chain \(expected)")
            expect(drawing.check == 0 && feed.task != .done, "no completion in local chain \(expected)")
        }
        try publish("idle", age: 8970)
        feed.follow(at: now - start)
        step(.lastIdle, .unknown, .idle)
        expect(feed.seen.isEmpty, "old idle never enters the fresh category list")
        try publish("busy")
        step(.busy, .running, .running)
        try publish("waiting", "input needed")
        step(.input, .input, .input)
        try publish("busy")
        step(.busy, .running, .running)
        try publish("waiting", "permission prompt")
        let beforeApproval = try Data(contentsOf: tempFile)
        step(.approval, .approval, .approval)
        let afterApproval = try Data(contentsOf: tempFile)
        expect(beforeApproval == afterApproval, "approval observation never writes to the source")
        now += 301
        step(.stale, .unknown, .unknown)
        try publish("busy")
        step(.busy, .running, .running)
        try publish("idle")
        step(.idle, .idle, .idle)
        try publish("idle", state: "failed")
        step(.invalid, .unknown, .unknown)
        try fm.removeItem(at: tempFile)
        step(.unreported, .unknown, .unknown)
        try publish("busy")
        processes[40] = record(40, 20, fixedRoot + "/b" + workerPath, start: start)
        step(.busy, .running, .running)
        processes[40] = nil
        step(.noSession, .unknown, .idle)
        expect(feed.seen == [.busy, .input, .approval, .idle], "record only valid fresh activity")
        print("PASS  fixed-path registration through poses, synthetic inputs, expiry, failed turn and exit")

        guard CommandLine.arguments.contains("--require-local") else {
            print("\(checks) process checks passed using fixtures")
            return
        }
        let actual = DesktopPresence.running.filter(\.isFinishedLaunching)
        let signed = actual.filter { CodeIdentity.desktop.matches($0.processIdentifier) }
        for app in signed {
            let pid = app.processIdentifier
            expect(!CodeIdentity.worker.matches(pid), "real desktop and Code signatures are distinct")
            expect(CodeProcess.current(pid) != nil, "read actual desktop process metadata")
        }
        let signal = DesktopCode.current()
        expect(!signed.isEmpty, "no signed desktop running")
        expect(CodeSignal.reported.contains(signal) || signal == .lastIdle, "no verified local record")
        print("\(checks) process checks passed, signed desktop count \(signed.count), local Code \(signal.title)")
    }
}
