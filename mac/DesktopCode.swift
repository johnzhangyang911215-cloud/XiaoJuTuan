import AppKit
import Darwin
import Security

enum CodeIdentity: String {
    case desktop = "com.anthropic.claudefordesktop"
    case helper = "com.anthropic.claudefordesktop.helper"
    case launcher = "disclaimer"
    case worker = "com.anthropic.claude-code"

    func matches(_ pid: pid_t) -> Bool {
        let flags = SecCSFlags()
        var code: SecCode?
        var requirement: SecRequirement?
        let attributes = [kSecGuestAttributePid as String: NSNumber(value: pid)] as CFDictionary
        let rule = "identifier \"\(rawValue)\" and anchor apple generic and certificate leaf[subject.OU] = Q6L2SF6YDW"
        guard SecCodeCopyGuestWithAttributes(nil, attributes, flags, &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(rule as CFString, flags, &requirement) == errSecSuccess,
              let requirement else { return false }
        return SecCodeCheckValidity(code, flags, requirement) == errSecSuccess
    }
}

// Process identity only. Never read command lines, environment, window titles or IPC.
struct CodeProcess: Equatable {
    let id: pid_t
    let parent: pid_t
    let path: String
    let started: TimeInterval

    static func current(_ id: pid_t) -> CodeProcess? {
        guard id > 1 else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.stride)
        guard proc_pidinfo(id, PROC_PIDTBSDINFO, 0, &info, size) == size,
              info.pbi_pid == id, info.pbi_uid == geteuid(),
              info.pbi_status == SRUN || info.pbi_status == SSLEEP else { return nil }
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let n = path.withUnsafeMutableBytes { proc_pidpath(id, $0.baseAddress, UInt32($0.count)) }
        guard n > 0 && n < path.count else { return nil }
        return CodeProcess(
            id: id, parent: pid_t(info.pbi_ppid), path: String(cString: path),
            started: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1e6)
    }

    static func children(_ id: pid_t) -> [pid_t] {
        var pids = [pid_t](repeating: 0, count: 256)
        let n = pids.withUnsafeMutableBytes { proc_listchildpids(id, $0.baseAddress, Int32($0.count)) }
        return Array(pids.prefix(max(0, Int(n))).filter { $0 > 1 })
    }
}

struct DesktopCode {
    let home: URL
    let children: (pid_t) -> [pid_t]
    let process: (pid_t) -> CodeProcess?
    let signed: (pid_t, CodeIdentity) -> Bool
    let read: (URL, CodeWorker, TimeInterval) -> CodeSignal

    private static let local = DesktopCode(
        home: FileManager.default.homeDirectoryForCurrentUser,
        children: CodeProcess.children, process: CodeProcess.current,
        signed: { $1.matches($0) }, read: CodeRegistry.read)

    static func current() -> CodeSignal {
        let desktops = DesktopPresence.running.filter(\.isFinishedLaunching).map(\.processIdentifier)
        return local.read(desktops: desktops, now: Date().timeIntervalSince1970)
    }

    private func isBundledCode(_ path: String) -> Bool {
        let base = home.appendingPathComponent("Library/Application Support/Claude").path + "/"
        let suffix = "/claude.app/Contents/MacOS/claude"
        guard path.hasPrefix(base), path.hasSuffix(suffix) else { return false }
        let parts = path.dropFirst(base.count).dropLast(suffix.count).split(separator: "/", omittingEmptySubsequences: false)
        guard !parts.contains(where: { $0.isEmpty || $0 == ".." || $0 == "." }) else { return false }
        switch parts.first {
        case "claude-code": return parts.count == 3
        case "claude-code-fixed": return parts.count == 2 && (parts[1] == "a" || parts[1] == "b")
        default: return false
        }
    }

    func read(desktops: [pid_t], now: TimeInterval) -> CodeSignal {
        var signals: [CodeSignal] = []
        for id in desktops {
            guard let desktop = process(id), desktop.path.hasSuffix("/Contents/MacOS/Claude") else { continue }
            let contents = URL(fileURLWithPath: desktop.path).deletingLastPathComponent()
                .deletingLastPathComponent().path
            func identity(of helper: CodeProcess) -> CodeIdentity? {
                if helper.path == contents + "/Helpers/disclaimer" { return .launcher }
                if helper.path.hasPrefix(contents + "/Frameworks/Claude Helper") { return .helper }
                return nil
            }
            // Descend only through Claude's own helpers. Never follow workers'
            // children, terminal shells, tools, or other installed Code runtimes.
            func visit(_ chain: [CodeProcess]) {
                guard let parent = chain.last else { return }
                for pid in children(parent.id) {
                    guard let child = process(pid), child.parent == parent.id else { continue }
                    if identity(of: child) != nil, chain.count <= 2 {
                        visit(chain + [child])
                        continue
                    }
                    guard isBundledCode(child.path) else { continue }
                    guard signed(desktop.id, .desktop),
                          chain.dropFirst().allSatisfy({ helper in
                              guard let role = identity(of: helper) else { return false }
                              return signed(helper.id, role)
                          }), signed(pid, .worker), process(pid) == child,
                          chain.allSatisfy({ process($0.id) == $0 }) else {
                        signals.append(.invalid)
                        continue
                    }
                    let worker = CodeWorker(pid: child.id, started: child.started)
                    let signal = read(home, worker, now)
                    guard process(pid) == child, chain.allSatisfy({ process($0.id) == $0 }) else { continue }
                    signals.append(signal)
                }
            }
            visit([desktop])
        }
        return CodeSignal.combine(signals)
    }
}
