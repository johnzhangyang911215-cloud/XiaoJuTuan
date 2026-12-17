# 构建与测试 · Build and test

目标为 macOS 13 或更高版本。使用带有 Swift 编译器及 macOS SDK 的 Xcode 或 Command Line Tools。应用仅依赖系统框架和仓库中的 17 张角色部件，无需另装 Claude、Blender、包管理器或小云。

Use a Mac with Xcode or Command Line Tools, a macOS SDK and Swift. Both architectures target macOS 13. All 17 character parts ship with the tree. App builds and default tests work offline without Claude, a package manager or the XiaoYun repository.

## 从源码运行 · Run from source

在仓库根目录运行下列命令。使用新的输出目录可保留已有应用。

Run these commands in the checkout. Use a fresh output directory to preserve existing apps.

```sh
tools/check.sh
tools/build.sh dist/preview
open dist/preview/XiaoJuTuan.app
```

运行后从屏幕右下角或菜单栏的小书打开菜单。要在不打开 Claude 的情况下试用，选「自动演示一轮（39 秒）」。首次运行默认跟随本机 Code。选择「跟随 Chat 和本机 Code」才会检测普通 Chat。只在菜单中主动选择「为 Chat 开启辅助功能…」时请求系统授权，详见[隐私说明](PRIVACY.md)。

Click the pet at the bottom right or the menu bar book. Try **Play one tour (39 seconds)** to see the animated scenes without Claude. The app defaults to local Code. Choose **Follow Chat and local Code** to opt in to Chat. Only the **Allow Accessibility for Chat…** menu item asks macOS for access. See the [privacy notes](PRIVACY.md).

| Command | Coverage |
| --- | --- |
| `tools/check.sh` | Synthetic turns, failed and stale activity, isolation, CPU and RAM arithmetic, process fixtures, bilingual rendering, five looks, four sizes and 1×/2× output. No live Code session needed. |
| `tools/check.sh --desktop` | Also shows a test panel. Checks the real menu, status polling, CPU and memory, language, size changes and the whole tour. Requires an interactive Mac desktop. Uses temporary preferences and captures the test view only. |
| `tools/check.sh --require-local` | Also requires an already running signed Claude Desktop with a verifiable local Code record. Historical idle is permitted. Never launches Claude or submits a task. |
| `tools/check.sh --require-chat` | Requires an already open standard Chat composer in a signed Claude Desktop and existing macOS Accessibility access for the test process. Prints only an enum. The installed app needs its own permission. |
| `XJT_ARCH=x86_64 tools/check.sh` | Runs the Intel test binaries. On Apple silicon, this requires Rosetta to be installed already. |

默认测试使用模拟数据和隐藏的测试窗口。`--desktop` 会打开测试小窗，读取本机状态并保存小窗自身的画面。`--require-local` 需要已经存在的桌面版本机 Code 会话。`--require-chat` 要求普通聊天窗口和测试进程已有权限，不会自动申请权限或发消息。正式应用和测试进程分别授权。请不要公开测试目录或输出里的本机信息。

Build intermediates and test frames stay in `.build/`. Set `XJT_BUILD_DIR` to an absolute path to move them. Choose a fresh output directory to build again, for example `tools/build.sh dist/second`. The scripts refuse to overwrite an existing app or archive.

## 分发包 · Packaging

```sh
tools/package.sh dist/release
(cd dist/release && shasum -a 256 -c SHA256SUMS)
```

The package script builds arm64 and x86_64 from source, merges the binaries, creates the icon, performs ad hoc signing and writes a ZIP and checksum. It extracts the archive and checks its contents, architectures and signature before returning. The checksum published with the release covers that exact ZIP. Local rebuilds can have different timestamps and checksums.

本测试版采用本地临时签名。没有 Developer ID 签名或 Apple 公证，脚本不会上传任何内容，也不会更改系统安全设置。

### v0.7.0-beta.1

- Built with Apple Swift 6.4.2 on macOS 27.2.1, using Swift 5 language mode. The minimum OS comes from the deployment target. macOS 13 itself was not tested.
- Arm64 ran natively. Intel checks ran via Rosetta. No physical Intel Mac was tested. The build SDK warned that its `libswiftCompatibilityPacks.a` lacked an Intel slice. The Intel executable did not reference the missing pack symbols.
- A live Chat turn on Claude Desktop 19.28495.1 in Traditional Chinese triggered a page turn and a return to standby with the local preview. The release detector also verified a second composer layout for readiness only. English and Simplified Chinese labels use fixtures. Public builds ship with Chat off and use their own macOS permission.
- A verified local session in Claude Desktop produced a historical idle observation. Busy, input, approval, loss of contact and failure paths were exercised with fixtures. See [how activity is interpreted](PRIVACY.md).
- 本机验证了 Apple 芯片和 Rosetta 转译下的 Intel 程序。未在 Intel 真机或最低版本 macOS 13 上验证。状态来源可能随 Claude 版本而变化。

## 动画与网页 · Media and website

Open `docs/index.html` to preview the static bilingual page. Add `?lang=zh` or `?lang=en` to force a language. GitHub Pages serves the `docs` directory directly. No app or session data enters the site.

With Node.js 22, run `node tests/DemoCheck.cjs` to check the versioned download links, controls, delayed image loads, and timing against the native 39-second tour offline. No npm dependencies are needed.

The generated media is already checked in. To render a separate copy with the native drawing code and synthetic poses, install FFmpeg with the `libwebp` and `libwebp_anim` encoders, then run the following.

```sh
tools/media.sh .build/demo-media
```

Set `FFMPEG` to the executable path if needed. The script writes frames to a temporary build subdirectory. Without an output argument it regenerates `docs/media/`. The optional procedural artwork sources in `art/` were made for Blender 5.2 and Cycles. Each script documents its arguments. Use a fresh destination for rendered parts.

网页动画、封面和示例小窗均由应用绘制代码配合模拟数据生成。重新生成媒体才需要 FFmpeg。重绘原始玩具部件才需要 Blender。
