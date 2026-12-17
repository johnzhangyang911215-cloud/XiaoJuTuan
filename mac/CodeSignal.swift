import Foundation

struct CodeWorker: Equatable {
    let pid: Int32
    let started: TimeInterval
}

// A process reports activity, not the outcome of a turn. This source cannot
// produce .done, nor can it infer a failure or cancellation from an idle worker.
enum CodeSignal: CaseIterable {
    case noSession, unreported, lastIdle, idle, stale, invalid, busy, otherWait, input, approval

    static let reported: [Self] = [.busy, .input, .approval, .otherWait, .idle]

    var task: SisterState {
        switch self {
        case .idle: return .idle
        case .busy: return .running
        case .input: return .input
        case .approval: return .approval
        case .noSession, .unreported, .lastIdle, .invalid, .stale, .otherWait: return .unknown
        }
    }

    var title: String {
        switch self {
        case .noSession: return localized("暂无信号", "No signal")
        case .unreported: return localized("已启动", "Started")
        case .lastIdle: return localized("已接入", "Linked")
        case .idle: return localized("空闲", "Idle")
        case .stale: return localized("信号过期", "Stale")
        case .invalid: return localized("状态未知", "Unknown")
        case .busy: return localized("工作中", "Working")
        case .otherWait: return localized("需查看", "Check app")
        case .input: return localized("等输入", "Input")
        case .approval: return localized("待审批", "Approval")
        }
    }

    var explanation: String {
        switch self {
        case .noSession: return localized("未检测到桌面版的本机 Code 会话。", "No matching local Code session was detected in Claude Desktop.")
        case .unreported: return localized("检测到本机 Code 进程，尚无可用的状态记录。", "A local Code process is running but has no activity record yet.")
        case .lastIdle: return localized("本机会话仍在，上次记录为空闲，已超过 5 分钟。", "Local session detected. Last recorded idle at least 5 minutes ago.")
        case .idle: return localized("Code 当前空闲，无法确认上一轮是否成功。", "Code is idle. The last outcome is unknown.")
        case .stale: return localized("状态记录超过 5 分钟未更新，已停止显示旧状态。", "No update for 5 minutes. Old activity has been cleared.")
        case .invalid: return localized("无法核实本机 Code 状态，暂不判断任务进度。", "Could not verify local Code activity.")
        case .busy: return localized("本机 Code 会话正在工作。", "A local Code session is working.")
        case .otherWait: return localized("Code 正在等待，请回到桌面版查看。", "Code is waiting. Check Claude Desktop for details.")
        case .input: return localized("请回到 Claude 的 Code 页补充输入。", "Return to the Code tab in Claude to respond.")
        case .approval: return localized("请回到 Claude 的 Code 页查看审批。小橘团只能提醒。", "Review the request in Claude's Code tab. This pet only shows alerts.")
        }
    }

    static func combine(_ workers: [CodeSignal]) -> CodeSignal {
        // Independent of PID order. Do not report idle while a peer is unreadable.
        for signal in [CodeSignal.approval, .input, .otherWait, .busy, .invalid, .stale, .unreported, .idle, .lastIdle] {
            if workers.contains(signal) { return signal }
        }
        return .noSession
    }

    // Only decode scalar registry fields. The host marker, if present, must
    // be local. Never extract sessionId, title, cwd, prompt or tool data.
    private struct Record: Decodable {
        let pid: Int32
        let startedAt: Int64
        let kind: String
        let entrypoint: String
        let hostSessionId: String?
        let status: String
        let waitingFor: String?
        let state: String?
    }

    static func decode(
        _ bytes: Data, worker: CodeWorker, modified: TimeInterval, now: TimeInterval
    ) -> CodeSignal {
        guard worker.pid > 1, worker.started.isFinite, worker.started > 0, now.isFinite, modified.isFinite,
              let record = try? JSONDecoder().decode(Record.self, from: bytes),
              record.kind == "interactive", record.pid == worker.pid, record.state == nil,
              record.entrypoint == "claude-desktop", record.hostSessionId?.hasPrefix("local_") != false
        else { return .invalid }
        let started = Double(record.startedAt) / 1000
        // Check the process birth time as well as the filename. PID reuse or clock
        // rollback must not revive a stale wait. Never refresh the mtime by polling.
        guard started >= worker.started - 1, started <= modified + 1, modified >= worker.started - 1,
              started <= now + 1, modified <= now + 1 else { return .invalid }
        let current: CodeSignal
        switch (record.status, record.waitingFor) {
        case ("idle", nil): current = .idle
        case ("busy", nil): current = .busy
        case ("waiting", "permission prompt"): current = .approval
        case ("waiting", "input needed"): current = .input
        case ("waiting", _): current = .otherWait
        default: return .invalid
        }
        // A signed, living worker can keep an unchanged idle record for hours.
        // Mark it as history, never as a fresh status or a completed turn.
        guard now - modified < 300 else { return current == .idle ? .lastIdle : .stale }
        return current
    }
}
