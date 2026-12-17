import Foundation

private var checks = 0
private func expect(_ yes: @autoclosure () -> Bool, _ name: String) {
    guard yes() else { fputs("FAIL  \(name)\n", stderr); exit(1) }
    checks += 1
}

@main struct ChatCheck {
    static func main() {
        // Only a verified stop-response action can start a page turn.
        for stop in ["停止回應", "停止回复", "Stop response"] {
            expect(ChatSignal.button(stop, enabled: true) == .replying, "explicit reply button \(stop)")
            expect(ChatSignal.button(stop, enabled: false) == .unavailable, "inactive stop button")
        }
        for ready in ["使用語音模式", "Use voice mode", "與 Claude 交談", "Talk to Claude", "傳送訊息", "发送消息", "Send message"] {
            expect(ChatSignal.button(ready, enabled: true) == .ready, "normal composer \(ready)")
        }
        expect(ChatSignal.button("口述輸入", enabled: true) == .unavailable, "dictation persists during a reply")
        for unsafe in ["", "Stop", "Stop recording", "停止錄音", "Stop response now", "Cancel", "Approve", "Retry", "普通文字"] {
            expect(ChatSignal.button(unsafe, enabled: true) == .unavailable, "ambiguous control must fail closed")
        }
        for label in ["Stop", "停止"] {
            expect(ChatSignal.button(label, enabled: true, desktopPrompt: true) == .replying,
                   "only interpret short Stop inside the verified desktop composer")
        }
        for label in ["Send", "傳送", "送出", "发送"] {
            expect(ChatSignal.button(label, enabled: true, desktopPrompt: true) == .ready,
                   "desktop send button")
        }
        for label in ["Stop recording", "停止聽寫", "Stop playback", "停止錄音", "Cancel dictation"] {
            expect(ChatSignal.button(label, enabled: true, desktopPrompt: true) == .unavailable,
                   "recording is not a reply")
        }
        var presence = DesktopPresence.open
        var code = CodeSignal.lastIdle
        var feed = SisterFeed(readCode: { code }, readDesktop: { presence })
        feed.follow(at: 0)
        feed.reportChat(.replying, at: 0.1)
        expect(feed.task == .unknown && feed.chat == nil, "existing Code-only preference ignores Chat")
        feed.follow(at: 1, trackCode: true, trackChat: true)
        feed.reportChat(.ready, at: 1.1)
        expect(feed.poseState == .idle && feed.task == .unknown, "composer readiness is not a result")
        feed.reportChat(.replying, at: 1.4)
        expect(feed.task == .running && feed.poseState == .running, "chat reply overrides the idle local worker")
        expect(Pose(feed.poseState, at: 1.8).page > 0.4, "the real page gesture plays")
        for t in [1.8, 2.2, 2.6, 3.0] {
            feed.advance(to: t)
            feed.reportChat(.replying, at: t)
            expect(feed.poseSince == 1.4, "polls must not reset the page")
        }
        for next in [ChatSignal.ready, .unavailable, .needsAccess] {
            feed.reportChat(.replying, at: 4)
            feed.reportChat(next, at: 4.4)
            expect(feed.task == .unknown && Pose(feed.poseState, at: 1.2).check == 0,
                   "stop, cancel, lost signal or disconnection never imply completion")
        }
        for source in CodeSignal.allCases {
            code = source
            feed.follow(at: 6)
            feed.reportChat(.replying, at: 6.1)
            switch source {
            case .approval, .input, .otherWait:
                expect(feed.task == source.task && !feed.chatInFront, "Code prompt takes precedence over Chat")
            default:
                expect(feed.task == .running, "Chat can run with \(source)")
            }
            feed.reportChat(.ready, at: 6.5)
            expect(feed.task == source.task, "return to independent Code state")
        }
        code = .noSession
        feed.follow(at: 7)
        feed.reportChat(.replying, at: 7.1)
        feed.advance(to: 10)
        expect(feed.task == .unknown && feed.chat == .unavailable, "a hung reader cannot leave the book open")
        feed.reportChat(.replying, at: 10.1)
        feed.rehearse(.done, at: 11)
        feed.reportChat(.replying, at: 11.2)
        expect(feed.task == .done && feed.chat == nil, "manual scene is isolated")
        feed.follow(at: 11.5)
        expect(feed.tracksChat && feed.task == .unknown, "return clears all synthetic results")
        feed.reportChat(.replying, at: 11.7)
        presence = .missing
        feed.advance(to: 14)
        expect(feed.task == .unknown && feed.chat == nil, "application exit invalidates the signal")
        feed.reportChat(.replying, at: 14.1)
        expect(feed.task == .unknown, "late result cannot revive a closed app")
        feed.follow(at: 15, trackCode: false)
        expect(!feed.tracksChat && feed.seenChat.isEmpty, "presence-only clears activity and diagnostic flags")
        print("\(checks) Chat status, arbitration, privacy and animation checks passed")
    }
}
