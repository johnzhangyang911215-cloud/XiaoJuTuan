<div align="center">

# 小橘团 · XiaoJuTuan

**一只住在 Mac 桌角、陪你等 Claude Code 的小机器人。**<br>
A tiny, book-loving Mac companion for Claude Code.

[下载 Mac 版 · Download ZIP](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.6.0-beta.1/XiaoJuTuan-macOS-0.6.0-beta.1.zip)　·　[互动预览](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/?lang=zh)　·　[Try the demo](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/?lang=en)　·　[English](#english)

[![小橘团翻页、抬眼等输入或审批、模拟收工 · Turning pages, asking for attention and a simulated checkmark](docs/media/preview.gif)](https://johnzhangyang911215-cloud.github.io/XiaoJuTuan/)

macOS 13+　·　Apple silicon + Intel　·　[v0.6.0-beta.1](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/tag/v0.6.0-beta.1)　·　[SHA-256](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.6.0-beta.1/SHA256SUMS)

</div>

## 你好，我是小橘团

[小云](https://github.com/johnzhangyang911215-cloud/XiaoYun)在桌角敲键盘的时候，姐姐小橘团更喜欢抱着本子读书。Code 忙着工作，她就翻一页。需要你接手，她会抬起眼睛，把本子抱紧一点。

**第一版公开测试。** 仅支持 Claude 桌面版的 **Code 页 → 本机运行**。上图为模拟演示。实机已核实本机会话和上次空闲记录，工作、输入和审批通过模拟数据验证。Chat、Cowork、终端、IDE 和远程会话尚未接入。

### 放到你的 Mac 上

1. 下载 [Mac 通用 ZIP](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.6.0-beta.1/XiaoJuTuan-macOS-0.6.0-beta.1.zip) 和 [SHA256SUMS](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.6.0-beta.1/SHA256SUMS)。在两个文件所在的目录运行 `shasum -a 256 -c SHA256SUMS` 核对文件。
2. 解压，将 `XiaoJuTuan.app` 放进「应用程序」并打开。测试版采用本地临时签名，未经 Apple 公证，macOS 可能拦截。也可以[自行构建](BUILD.md)。
3. 在屏幕右下角找到她。拖动就能挪位置，点她或菜单栏的小书打开菜单。试试「自动演示一轮（39 秒）」，不用安装或登录 Claude。演示结束后会恢复原先的检测模式。
4. 已有本机 Code 会话时，选「跟随本机 Code」，打开「接入情况」。切换到「仅看应用开关」即可停止读取 Code 状态。

| 看到的提示 | 含义 |
| --- | --- |
| 工作中 | 正在翻页，本机记录显示 Code 忙碌 |
| 等输入 / 待审批 | 抬眼显示问号或感叹号，请回到 Claude 操作。她无法代为审批 |
| 需查看 | Code 在等待，具体原因无法确认 |
| 已接入 · 上次记录空闲 | 本机进程还在，最近一次空闲记录已超过 5 分钟，当前进度未知 |
| 暂无信号 / 信号过期 / 状态未知 | 缺少可核实的新状态，她会停下旧动作 |

**只有模拟成功会打勾。** 真实记录无法确认任务结果。空闲、出错、中断、断连和无数据都不会触发完成动作。

菜单里可选 5 套外观、4 档大小和中英文。CPU 和内存是**整台 Mac** 的负载，内存为估算值。首次 CPU 采样显示「—」，隐藏负载后停止采样。应用遵循系统的「减弱动态效果」设置。

## English

XiaoJuTuan is [XiaoYun’s](https://github.com/johnzhangyang911215-cloud/XiaoYun) quieter big sister. She turns pages while Code works. When it needs a response, she looks up from her notebook.

**First public beta.** This build tracks local sessions in the **Code tab of Claude Desktop**. A real Mac verified the local process and a previous idle record. Busy, input and approval paths were checked with simulated records. Chat, Cowork, terminal, IDE and remote sessions are unsupported.

1. Download the [universal Mac ZIP](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.6.0-beta.1/XiaoJuTuan-macOS-0.6.0-beta.1.zip) and [SHA256SUMS](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/download/v0.6.0-beta.1/SHA256SUMS). Put both files together and run `shasum -a 256 -c SHA256SUMS` in that directory.
2. Unzip and move `XiaoJuTuan.app` to Applications. This beta is ad hoc signed and has no Apple notarization. macOS may block it. You can also [build from source](BUILD.md).
3. Drag the pet to move her. Click her or the menu bar book to change language, choose five looks and four sizes, or play the 39-second tour without Claude. The tour restores your previous mode.
4. For a local Code session, choose **Follow local Code → Connection details**. Select **App presence only** to stop reading Code activity.

“Input” and “Approval” are reminders. Respond in Claude. “Linked” means a verified worker still exists and its last idle record is at least five minutes old. A stale record cannot establish current activity. **Only the simulated success scene shows a checkmark.** Idle, errors, cancellation and connection loss never imply success.

Optional meters show whole-Mac CPU and estimated physical memory use. CPU starts with a dash until there are two samples. Hiding the meters stops sampling. The pet respects Reduce Motion.

## 隐私与反馈 · Privacy and feedback

默认跟随本机 Code。应用只解码必要状态字段，不打开对话记录，不提取任务标题或正文，不调用 Claude 服务，不安装钩子，不上传数据。反馈问题时请勿附带真实会话记录、日志、任务内容或个人路径。

Local tracking is on by default. The app uses selected activity fields, never opens transcripts or extracts task text, and includes no service calls, hooks or telemetry. Please keep session files, personal paths, prompts and logs out of public issues.

[本地数据说明 · Privacy](PRIVACY.md) · [构建与测试 · Build](BUILD.md) · [发布记录 · Releases](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/releases/tag/v0.6.0-beta.1) · [反馈 · Issues](https://github.com/johnzhangyang911215-cloud/XiaoJuTuan/issues) · [小云 · XiaoYun](https://johnzhangyang911215-cloud.github.io/XiaoYun/)

Independent project, unaffiliated with Anthropic or OpenAI. [Project notice](NOTICE.md)
