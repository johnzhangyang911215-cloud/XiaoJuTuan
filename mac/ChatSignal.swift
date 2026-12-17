import Foundation

/// A visible composer action describes the current UI, never the outcome of a turn.
/// No payload, session identifier or event history crosses this boundary.
enum ChatSignal: CaseIterable {
    case needsAccess, unavailable, ready, replying

    static func button(_ label: String, enabled: Bool, desktopPrompt: Bool = false) -> Self {
        guard enabled else { return .unavailable }
        // Short labels are only meaningful in the desktop prompt's trailing
        // action slot. Recording and playback controls never count as replies.
        switch label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "stop", "停止": return desktopPrompt ? .replying : .unavailable
        case "send", "傳送", "送出", "发送": return desktopPrompt ? .ready : .unavailable
        case "stop response", "stop claude response", "停止回复", "停止回覆", "停止回應", "停止回应":
            return .replying
        case "use voice mode", "使用語音模式", "使用语音模式",
             "talk to claude", "與 claude 交談", "与 claude 交谈",
             "send message", "傳送訊息", "送出訊息", "发送消息":
            return .ready
        default: return .unavailable
        }
    }

    var title: String {
        switch self {
        case .needsAccess: return localized("待授权", "Permission")
        case .unavailable: return localized("未识别", "No signal")
        case .ready: return localized("待机", "Ready")
        case .replying: return localized("回复中", "Replying")
        }
    }

    var explanation: String {
        switch self {
        case .needsAccess:
            return localized(
                "系统设置 → 隐私与安全 → 设备控制和数据访问（部分系统称为「辅助功能」）。仅允许当前使用的小橘团。Code 不受影响。",
                "In System Settings → Privacy & Security, allow Accessibility access for this copy of XiaoJuTuan. Code still works.")
        case .unavailable:
            return localized("未识别当前聊天输入区，无法判断回复状态。", "The current Chat controls are unavailable. Reply status is unknown.")
        case .ready:
            return localized("已识别聊天输入区。无法判断上一轮是否成功。", "Chat controls detected. The last outcome is unknown.")
        case .replying:
            return localized("聊天输入区显示「停止回复」。小橘团不会点击它。", "Chat shows Stop response. The pet never presses it.")
        }
    }

    func hasPriority(over code: CodeSignal?) -> Bool {
        switch code {
        case .approval, .input, .otherWait, .busy: return false
        default: return self == .replying || self == .ready && (code == nil || code == .noSession || code == .idle || code == .lastIdle)
        }
    }
}
