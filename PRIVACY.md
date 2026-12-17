# 本地状态与隐私 · Local activity and privacy

## Mac 应用

- **默认跟随本机 Code**。约每 1.5 秒查看 Claude 桌面版是否运行。仅在它已启动且检测开启时，核对当前用户的本机进程、父子关系、路径、启动时间和代码签名。选择「仅看应用开关」可停用任务检测。演示期间暂停检测。
- **只读本地状态记录**。只为符合条件的进程打开 `~/.claude/sessions/<pid>.json`，文件须为当前用户所有的常规文件，最多 16 KiB。拒绝链接和读取中发生替换的文件。会将这份小文件读入内存，只解码下表列出的字段，忽略其他字段。不会打开对话历史、项目文件或工具日志，不提取任务标题、提示词、回复、工作目录或凭证。
- **只提醒**。不发起 Claude 请求，不启动 Claude，不装钩子，不自动审批，不写回状态文件，也不上传数据。本地记录格式随客户端版本可能变化，无法核实时停止显示旧状态。
- **整机负载可关**。使用系统计数器估算整台 Mac 的 CPU 和物理内存占用，约每 2.1 秒更新。关闭显示即停止采样。演示中的 Mac 小窗依然显示本机负载，网页中的数值始终为样例。
- **保存的内容**。偏好设置只保存语言、外观、是否跟随 Code 和是否显示负载。「接入情况」只在内存记录本次运行中见过的状态类别，停用任务检测或退出即清除。没有逐条事件日志。

## What the Mac app does

**Follow local Code** is on by default. About every 1.5 seconds the pet checks whether Claude Desktop is running. When tracking is enabled and the desktop app is open, the pet validates a local worker using process identity, ancestry, executable path, start time and code signatures. **App presence only** stops Code activity reads. Demos pause both checks.

For a matching worker, the app reads one local activity record at `~/.claude/sessions/<pid>.json`. The whole small record enters memory. Only the fields listed below are decoded. Files must be regular, owned by the current user, no larger than 16 KiB, and unlinked from other names. Symlinks, detectable replacements and partial reads are rejected. The app never opens conversation histories, project files or tool logs. It does not extract prompts, replies, task titles, credentials or working directories.

| Fields | Purpose |
| --- | --- |
| `pid`, `startedAt` | Match the process and guard against PID reuse. |
| `kind`, `entrypoint`, optional `hostSessionId` | Check the interactive desktop entry point and a local marker when present. |
| `status`, `waitingFor`, `state` | Recognize activity and explicit waits. Reject conflicting or unexpected states. |

The app does not launch Claude, call its services, install hooks, approve requests, write to the activity record or send telemetry. These fields are version-dependent and may change. If multiple sessions qualify, explicit approval and input prompts have priority.

Preferences store language, appearance, tracking and meter choices. **Connection details** keeps a set of observed categories in memory until tracking is disabled or the app exits. No event history is recorded. The optional whole-Mac CPU and RAM estimates use system counters about every 2.1 seconds. Hiding the meters stops sampling. During the Mac demo, those counters still reflect your machine.

## 信号边界 · Interpretation

- 状态超过五分钟未更新后，不再显示旧的工作或等待提示。已核实的存活进程若最后记录为空闲，则显示「已接入 · 上次记录空闲」。
- After five minutes without a fresh update, busy and waiting states expire. A previously idle, still-verified worker is shown as **Linked · Last seen idle**. This is historical information.
- 实时数据无法判断最终结果。成功打勾仅属于模拟演示。Live activity cannot establish success. The checkmark is reserved for a simulated successful turn.
- 网页只使用预先生成的素材和模拟状态。The [web demo](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/) displays sample data and pre-rendered artwork. It has no connection to the Mac app, no analytics scripts and no access to local sessions. GitHub hosts the web page and downloads.

[Process checks](mac/DesktopCode.swift) · [File checks](mac/CodeRegistry.swift) · [Field decoding](mac/CodeSignal.swift) · [Mode switching](mac/SisterFeed.swift) · [Meters](mac/HostUsage.swift)
