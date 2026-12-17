# 本地状态与隐私 · Local activity and privacy

## Mac 应用

- **普通 Chat 可选**。「跟随 Chat 和本机 Code」模式只在 Claude 已运行时检查已验证签名的桌面程序。系统权限本身较广。应用只通过辅助功能读取窗口是否最小化、控件层级与角色、界面样式标记和已确认输入区右侧操作按钮的可用性及无障碍描述。不读输入框的值、选中的文本、聊天正文、窗口标题或网址，不发送按键、点击或辅助功能事件。不会在启动时请求权限。
- **启停和时效**。测试机的授权入口是「系统设置 → 隐私与安全 → 设备控制和数据访问」，其他版本可能叫「辅助功能」。仅授权需要的构建。选择「跟随本机 Code」停止 Chat 检测。选择「仅看应用开关」或进入演示暂停两类检测。两次聊天检测间隔至少约 0.55 秒，过期或不再匹配的控件不会保留工作状态。检测期间只在内存保留状态类别。
- **实测范围**。在 macOS 的 Claude 桌面版 19.28495.1 中，普通 Chat 的繁体界面观察到了「停止回應」和「使用語音模式」。口述输入按钮在两种状态下均存在，不能用来判断回复。另一种带标题栏的输入区只实测到了待机，因此只能报告待机或未识别。简体及英文映射使用固定样本。检测要求只有一个未最小化的桌面窗口，并能识别主输入区。项目页的适配逻辑留作隔离测试，未接入实时路径。没有通过聊天按钮推断审批、成功、报错或联网情况。
- **默认跟随本机 Code**。约每 1.5 秒查看 Claude 桌面版是否运行。仅在它已启动且检测开启时，核对当前用户的本机进程、父子关系、路径、启动时间和代码签名。选择「仅看应用开关」可停用任务检测。演示期间暂停检测。
- **只读本地状态记录**。只为符合条件的进程打开 `~/.claude/sessions/<pid>.json`，文件须为当前用户所有的常规文件，最多 16 KiB。拒绝链接和读取中发生替换的文件。会将这份小文件读入内存，只解码下表列出的字段，忽略其他字段。不会打开对话历史、项目文件或工具日志，不提取任务标题、提示词、回复、工作目录或凭证。
- **只提醒**。不发起 Claude 请求，不启动 Claude，不装钩子，不自动审批，不写回状态文件，也不上传数据。本地记录格式随客户端版本可能变化，无法核实时停止显示旧状态。
- **整机负载可关**。使用系统计数器估算整台 Mac 的 CPU 和物理内存占用，约每 2.1 秒更新。关闭显示即停止采样。演示中的 Mac 小窗依然显示本机负载，网页中的数值始终为样例。
- **保存的内容**。偏好设置只保存语言、外观、Code 和 Chat 检测开关以及是否显示负载。「接入情况」只在内存记录本次运行中见过的状态类别，停用任务检测或退出即清除。没有逐条事件日志。

## What the Mac app does

**Follow Chat and local Code** adds an optional Accessibility check for the signed desktop app. macOS grants broad access. This implementation samples only the window's minimized state, structural UI roles, style markers and the enabled state and descriptions of actions in the main composer. It never reads editable values, selection, messages, window titles or URLs. It has no control channel. The indicator is cleared on an unrecognized layout or after two seconds without fresh evidence. Choose Code alone to disable Chat polling, or revoke the permission in System Settings.

On Claude Desktop 19.28495.1, the Traditional Chinese reply and voice-mode controls changed during an ordinary Chat turn. The persistent dictation button does not indicate activity. Only readiness was verified in a second layout with a title row. That layout can only report ready or unavailable. English and Simplified Chinese mappings use fixtures. The reader accepts a single non-minimized desktop window. Project and Cowork activity are excluded from the live path.

**Follow local Code** is on by default. About every 1.5 seconds the pet checks whether Claude Desktop is running. When tracking is enabled and the desktop app is open, the pet validates a local worker using process identity, ancestry, executable path, start time and code signatures. **App presence only** stops both Code and Chat activity checks. Demos pause both checks.

For a matching worker, the app reads one local activity record at `~/.claude/sessions/<pid>.json`. The whole small record enters memory. Only the fields listed below are decoded. Files must be regular, owned by the current user, no larger than 16 KiB, and unlinked from other names. Symlinks, detectable replacements and partial reads are rejected. The app never opens conversation histories, project files or tool logs. It does not extract prompts, replies, task titles, credentials or working directories.

| Fields | Purpose |
| --- | --- |
| `pid`, `startedAt` | Match the process and guard against PID reuse. |
| `kind`, `entrypoint`, optional `hostSessionId` | Check the interactive desktop entry point and a local marker when present. |
| `status`, `waitingFor`, `state` | Recognize activity and explicit waits. Reject conflicting or unexpected states. |

The app does not launch Claude, call its services, install hooks, approve requests, write to the activity record or send telemetry. These fields are version-dependent and may change. If multiple sessions qualify, explicit approval and input prompts have priority.

Preferences store language, appearance, tracking and meter choices. **Connection details** keeps a set of observed categories in memory until tracking is disabled or the app exits. No event history is recorded. The optional whole-Mac CPU and RAM estimates use system counters about every 2.1 seconds. Hiding the meters stops sampling. During the Mac demo, those counters still reflect your machine.

## 信号边界 · Interpretation

- Code 状态超过五分钟未更新后，不再显示旧的工作或等待提示。已核实的存活进程若最后记录为空闲，则显示「已接入 · 上次记录空闲」。
- After five minutes without a fresh update, busy and waiting states expire. A previously idle, still-verified worker is shown as **Linked · Last seen idle**. This is historical information.
- 实时数据无法判断最终结果。成功打勾仅属于模拟演示。Live activity cannot establish success. The checkmark is reserved for a simulated successful turn.
- 网页只使用预先生成的素材和模拟状态。The [web demo](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/) displays sample data and pre-rendered artwork. It has no connection to the Mac app, no analytics scripts and no access to local sessions. GitHub hosts the web page and downloads.

[Chat controls](mac/DesktopChat.swift) · [Chat mapping](mac/ChatSignal.swift) · [Process checks](mac/DesktopCode.swift) · [File checks](mac/CodeRegistry.swift) · [Field decoding](mac/CodeSignal.swift) · [Mode switching](mac/SisterFeed.swift) · [Meters](mac/HostUsage.swift)
