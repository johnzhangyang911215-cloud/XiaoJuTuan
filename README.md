<div align="center">

# 小橘团 · XiaoJuTuan

**Claude 回复时，她在桌角翻书。Code 等你时，她抬头提醒。**<br>
A tiny Mac companion for Claude Desktop’s Chat and local Code sessions.

[下载 Mac 版 · Download ZIP](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.7.0-beta.1/XiaoJuTuan-macOS-0.7.0-beta.1.zip)　·　[互动预览](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/?lang=zh)　·　[Try the demo](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/?lang=en)　·　[English](#english)

[**Mac 备用下载 · Mac ZIP mirror**](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/downloads/XiaoJuTuan-macOS-0.7.0-beta.1.zip)　·　6.80 MiB　·　[备用校验文件 · SHA-256](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/downloads/SHA256SUMS)

[![小橘团翻页、抬眼等输入或审批、模拟收工 · Turning pages, asking for attention and a simulated checkmark](docs/media/preview.gif)](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/)

macOS 13+　·　Apple silicon + Intel　·　[v0.7.0-beta.1](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/tag/v0.7.0-beta.1)　·　[SHA-256](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.7.0-beta.1/SHA256SUMS)

</div>

## 你好，我是小橘团

[小云](https://github.com/johnzhangyang911215-cloud/XiaoYun)在桌角敲键盘的时候，姐姐小橘团更喜欢抱着本子读书。Code 忙着工作，她就翻一页。需要你接手，她会抬起眼睛，把本子抱紧一点。

**0.7 公开测试版新增普通 Chat 联动。** 小橘团把书翻了个面，书页朝向她，蓝色星星封面朝向你。普通 Chat 正在回复时，她会翻页，停止回复时就收书。Code 若在等你输入或审批，她会优先抬眼提醒。上方动图是模拟演示。

### 放到你的 Mac 上

1. 下载 [Mac 通用 ZIP](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.7.0-beta.1/XiaoJuTuan-macOS-0.7.0-beta.1.zip) 和 [SHA256SUMS](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.7.0-beta.1/SHA256SUMS)。如果下载超时，可从备用入口获取相同的 [ZIP](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/downloads/XiaoJuTuan-macOS-0.7.0-beta.1.zip) 和 [校验文件](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/downloads/SHA256SUMS)。在两个文件所在的目录运行 `shasum -a 256 -c SHA256SUMS` 核对文件。
2. 解压，将 `XiaoJuTuan.app` 放进「应用程序」并打开。测试版采用本地临时签名，未经 Apple 公证，macOS 可能拦截。也可以[自行构建](BUILD.md)。
3. 在屏幕右下角找到她。拖动就能挪位置，点她或菜单栏的小书打开菜单。试试「自动演示一轮（39 秒）」，不用安装或登录 Claude。演示结束后会恢复原先的检测模式。
4. 首次启动默认选择「跟随本机 Code」。在 Claude 桌面版的 Code 页选择本机运行。点小橘团 →「接入情况」可以查看检测结果。

### 让她跟上普通 Chat

1. 在 Claude 桌面版打开一个普通聊天窗口，保持该窗口未最小化。点小橘团 →「跟随 Chat 和本机 Code」。
2. 如果显示「Chat 待授权」，选择「为 Chat 开启辅助功能…」。在「系统设置 → 隐私与安全 → 设备控制和数据访问」（部分版本为「辅助功能」）中允许当前使用的 `XiaoJuTuan.app`。这是范围较广的系统权限，使用 Code 或演示无需开启。换版本后可能需要重新授权。
3. 看到「Chat 待机」即可正常聊天。回复时显示「Chat 回复中」。选「跟随本机 Code」可停用 Chat，选「仅看应用开关」可停用两种任务检测。可随时在系统设置中撤销权限。

**实测范围**　Claude 桌面版 19.28495.1 的繁体界面已实测普通聊天的翻页和收书，以及本机 Code 会话和历史空闲记录。简体和英文按钮、Code 工作、输入和审批信号用样本验证。项目页、Cowork、浏览器、终端、IDE 和远程会话未接入。界面变动或打开多个窗口可能导致无法识别。

| 看到的提示 | 含义 |
| --- | --- |
| Chat 待机 / 回复中 | 能识别聊天输入区。显示停止回复按钮时翻页 |
| Chat 未识别 | 请检查是否只打开了一个普通聊天窗口且没有最小化 |
| 工作中 | 正在翻页，本机记录显示 Code 忙碌 |
| 等输入 / 待审批 | 抬眼显示问号或感叹号，请回到 Claude 操作。她无法代为审批 |
| 需查看 | Code 在等待，具体原因无法确认 |
| 已接入 · 上次记录空闲 | 本机进程还在，最近一次空闲记录已超过 5 分钟，当前进度未知 |
| 暂无信号 / 信号过期 / 状态未知 | 缺少可核实的新状态，她会停下旧动作 |

**只有模拟成功会打勾。** 真实记录无法确认任务结果。空闲、出错、中断、断连和无数据都不会触发完成动作。

菜单里可选 5 套外观、4 档大小和中英文。CPU 和内存是**整台 Mac** 的负载，内存为估算值。首次 CPU 采样显示「—」，隐藏负载后停止采样。应用遵循系统的「减弱动态效果」设置。

## English

XiaoJuTuan is [XiaoYun’s](https://github.com/johnzhangyang911215-cloud/XiaoYun) quieter big sister. She turns pages while Code works. When it needs a response, she looks up from her notebook.

**New in 0.7 beta**　She turns the pages of her blue notebook while Claude replies in a standard Chat window and puts the book away when the reply stops. Code input and approval requests take priority.

1. Download the [universal Mac ZIP](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.7.0-beta.1/XiaoJuTuan-macOS-0.7.0-beta.1.zip) and [SHA256SUMS](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.7.0-beta.1/SHA256SUMS). If the download times out, the mirror has the same [ZIP](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/downloads/XiaoJuTuan-macOS-0.7.0-beta.1.zip) and [checksum file](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/downloads/SHA256SUMS). Put both files together and run `shasum -a 256 -c SHA256SUMS` in that directory.
2. Unzip and move `XiaoJuTuan.app` to Applications. This beta is ad hoc signed and has no Apple notarization. macOS may block it. You can also [build from source](BUILD.md).
3. Drag the pet to move her. Click her or the menu bar book to change language, choose five looks and four sizes, or play the 39-second tour without Claude. The tour restores your previous mode.
4. **Follow local Code** is the default. Use a local session in Claude Desktop’s Code tab and check **Connection details**.

### Follow a Chat reply

1. Keep a single standard Claude Desktop Chat window open and unminimized. Click the pet and select **Follow Chat and local Code**.
2. If she shows “Chat Permission”, select **Allow Accessibility for Chat…**. Allow your copy of `XiaoJuTuan.app` under **System Settings → Privacy & Security**. The pane may be called Accessibility. This grants broad system access. Code and the demo work without it. A new build may require a fresh grant.
3. Look for “Chat Ready” and “Chat Replying”. Choose **Follow local Code** to stop checking Chat or **App presence only** to stop both activity checks. You can revoke access in System Settings.

We observed a live reply and return to idle in the Traditional Chinese UI of Claude Desktop 19.28495.1. We verified a local Code session and a prior idle record. English and Simplified Chinese controls and Code busy, input and approval states were tested with fixtures. Projects, Cowork, browsers, terminals, IDEs and remote sessions are unsupported. Multiple windows or UI changes can prevent detection.

“Input” and “Approval” are reminders. Respond in Claude. “Linked” means a verified worker still exists and its last idle record is at least five minutes old. A stale record cannot establish current activity. **Only the simulated success scene shows a checkmark.** Idle, errors, cancellation and connection loss never imply success.

Optional meters show whole-Mac CPU and estimated physical memory use. CPU starts with a dash until there are two samples. Hiding the meters stops sampling. The pet respects Reduce Motion.

## 隐私与反馈 · Privacy and feedback

默认跟随本机 Code。普通 Chat 检测由你开启，只检查窗口结构和输入区操作按钮。Code 只解码必要状态字段，不打开对话记录，不提取任务标题或正文，不调用 Claude 服务，不安装钩子，不上传数据。反馈问题时请勿附带真实会话记录、日志、任务内容或个人路径。

Local Code tracking is on by default. Optional Chat detection checks the window structure and composer controls. The app never reads messages, sends service requests, installs hooks or uploads telemetry. Please keep session files, personal paths, prompts and logs out of public issues.

[本地数据说明 · Privacy](PRIVACY.md) · [构建与测试 · Build](BUILD.md) · [发布记录 · Releases](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/tag/v0.7.0-beta.1) · [反馈 · Issues](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/issues) · [小云 · XiaoYun](https://johnzhangyang911215-cloud.github.io/XiaoYun/)

Independent project, unaffiliated with Anthropic or OpenAI. [Project notice](NOTICE.md)
