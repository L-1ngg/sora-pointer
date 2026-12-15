<h1 align="center">Sora Pointer · 穹指针</h1>

<p align="center">以春日野穹为主题的 macOS 动态鼠标指针</p>

<p align="center">
  <a href="https://github.com/L-1ngg/sora-pointer/actions/workflows/ci.yml"><img alt="素材与脚本检查" src="https://github.com/L-1ngg/sora-pointer/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <a href="https://github.com/L-1ngg/sora-pointer/actions/workflows/macos.yml"><img alt="macOS 构建" src="https://github.com/L-1ngg/sora-pointer/actions/workflows/macos.yml/badge.svg?branch=main"></a>
</p>

<p align="center">
  <a href="#安装"><strong>安装</strong></a> ·
  <a href="#试用与设置">试用与设置</a> ·
  <a href="#恢复原指针">恢复原指针</a> ·
  <a href="#从源码构建">从源码构建</a> ·
  <a href="https://github.com/L-1ngg/sora-pointer/issues/new/choose">反馈问题</a>
</p>

<p align="center">
  <a href="art/motion/gif/default.gif"><img src="art/static/png/96/default.png" width="88" alt="常规选择，穹从箭头旁探头"></a>
  <a href="art/motion/gif/pointer.gif"><img src="art/static/png/96/pointer.png" width="88" alt="链接选择，穹扶着手形指针"></a>
  <a href="art/motion/gif/text.gif"><img src="art/static/png/96/text.png" width="88" alt="文本选择，穹捧着书"></a>
  <a href="art/motion/gif/ew-resize.gif"><img src="art/static/png/96/ew-resize.png" width="88" alt="水平调整，穹横握尺子"></a>
  <a href="art/motion/gif/zoom-in.gif"><img src="art/static/png/96/zoom-in.png" width="88" alt="放大，穹闭起一只眼睛举着放大镜"></a>
  <a href="art/motion/gif/progress.gif"><img src="art/static/png/96/progress.png" width="88" alt="后台处理，穹抱着时钟等待风车转动"></a>
</p>

<p align="center">
  <sub>点击指针查看动画 · <a href="art/static/overview.png">全部 38 种指针</a> · <a href="art/motion/gif/">动画画廊</a> · <a href="art/portraits.png">角色原画</a></sub>
</p>

## 安装

需要 **macOS 14 或更高版本**。测试镜像同时包含 Apple 芯片和 Intel 版本，目前仅在 Apple 芯片的 Mac 上实测。Windows 和 Linux 暂无安装包。

> [!IMPORTANT]
> 文件名带 `-local` 的测试包使用临时签名，未经 Apple 公证，macOS 可能阻止打开。升级前请先停用旧主题，确认原指针已恢复，再退出旧版应用。

1. 打开 [macOS 构建](https://github.com/L-1ngg/sora-pointer/actions/workflows/macos.yml)，选择一次成功的**手动构建**，在 **Artifacts** 下下载 `SoraPointer-macOS-…` 并解压。测试包保留 7 天，暂无可用构建时可[从源码运行](#从源码构建)。
2. 在解压目录打开终端，运行 `shasum -a 256 -c *.dmg.sha256`。结果为 `OK` 表示镜像与构建时的文件一致。
3. 打开 DMG，把 `SoraPointer.app` 拖入 `Applications`，弹出镜像，从「应用程序」打开穹指针。

## 试用与设置

首次启动时主题关闭。建议先试用「常用」组，再决定保留哪些指针。

1. 用左右方向键切换 10 个分组。把鼠标移入预览圆环，点击圆心检查落点。
2. 点击**本组全局试用 30 秒**，只替换本组勾选的指针。到时自动恢复，也可以在设置窗口按 `Esc` 提前结束。
3. 点击**启用主题**，应用所有分组的勾选项。默认勾选本机可替换的全部状态。若只想启用几项，请先在「批量选择」中清空所有分组，再逐项勾选。

关闭窗口后主题继续生效。点击菜单栏的指针图标，选择「设置与预览…」即可返回。修改外观或勾选项前请先停用主题。

| 设置 | 默认值 | 可选项 |
| --- | --- | --- |
| 指针大小 | 48 pt | 32 或 48 pt |
| 穹妹大小 | 150% | 100% 至 200%，每档 25%。横排和竖排文本上限为 125% |
| 常规表情 | 温和 | [温和探头](art/motion/gif/default.gif) 或 [傲娇偷看](art/motion/gif/tsundere.gif)，只影响常规箭头 |
| 指针模式 | 动态 | 动态或静态 |

「穹妹大小」只调整角色比例，指针大小和点击位置不变。

应用会记住外观、勾选项和上次查看的分组。「登录时启动」和「启动时启用主题」默认都关闭。两项都打开后，登录时会尝试在后台启用上次的选择。若上次退出后仍有备份待恢复，应用会先提示恢复。

## 恢复原指针

在菜单栏选择「停用主题并恢复原指针」，或在设置窗口点击「停用并恢复」。试用期间，菜单项显示为「结束试用并恢复」。正常退出时应用也会尝试恢复启用前的指针。

### 异常退出后恢复

重新打开穹指针，点击「恢复原指针」。如果已安装到「应用程序」，也可以用下面的终端命令恢复。

```sh
/Applications/SoraPointer.app/Contents/MacOS/SoraPointer restore
```

从源码运行时，在仓库根目录执行 `swift run --package-path macos SoraPointer restore`。若另一个穹指针实例仍在运行并使用备份，请从该实例停用主题。

**卸载前**，关闭两项启动选项，停用主题，确认原指针已恢复再退出并删除应用。恢复失败时请保留应用和 `~/Library/Application Support/SoraPointer/` 下的备份。

## 常见问题

### 为什么能预览 38 种指针，却不能全部勾选？

窗口可以展示全部素材。全局替换依赖 macOS 私有接口，应用会先检查每种系统指针能否原样恢复。将鼠标停在「仅窗口预览」上可查看原因。自行绘制指针的应用可能仍显示自己的样式。

在 macOS 27.2.1 上实测，**32 种状态可同时启用**。其他系统版本以本机检查结果为准。

- 手写、全向滚动、询问拖放方式、人员选择和位置选择目前只提供窗口预览。
- 测试机上的系统等待彩球有 30 帧，无法原样恢复，因此保留系统彩球。后台处理仍可显示[蓝紫风车](art/motion/gif/progress.gif)。
- 禁止放下与禁止操作共用一个系统指针，勾选「禁止操作」即可同时设置两项。

### 为什么桌面上的动画和预览不同？

启用前，窗口按原始动画预览，每 6 秒播放 120 帧。全局启用时，应用先尝试 120 帧，系统不接受时依次尝试 24 帧和静态图。启用后，对应的预览卡片会显示实际采用的模式。测试机使用的是 24 帧动画。

### 唤醒或换屏后出现警告三角形怎么办？

Mac 唤醒、切换账户或显示器配置变化后，应用会自动检查已启用的指针。也可以从菜单栏选择「检查指针状态」。

| 提示 | 处理方式 |
| --- | --- |
| 已还原 | 确认列表后点击「重新应用已还原的 … 项」。只恢复这些项目的主题效果，保留最初的备份 |
| 外部改动 | 应用会保留其他程序的改动。恢复时如有冲突，会在备份目录另存记录 |
| 检查或写入失败 | 悬停查看原因，待系统稳定后重新检查 |
| 备份异常 | 保持当前应用运行，点击「停用并恢复」，用内存中的记录恢复。失败时请保留应用并重试 |

主屏在 1× 和 2× 之间切换时，已启用的指针保持原点击位置。需要按新倍率显示时，先停用再启用。30 秒试用包含休眠时间，期间不提供重新应用。

## 从源码构建

在 macOS 上使用 Swift 5.9 或更高版本，从仓库根目录直接运行应用。

```sh
swift run --package-path macos SoraPointer
```

这条命令会读取仓库中的素材。要生成可独立使用的 `.app`，还需安装 WebP 编码工具 `cwebp`。可用 `brew install webp` 安装，或将可执行文件放入 `macos/.build/tools/`。

```sh
sh macos/build-app.sh
open macos/.build/SoraPointer.app
```

<details>
<summary>命令行检查与限时试用</summary>

以下两条命令都不会替换全局指针。`check-assets` 检查静态素材和动画解码，无需图形桌面。`check` 还会检查系统指针的恢复能力，可指定人物比例，例如 `check 175`。

```sh
swift run --package-path macos SoraPointer check-assets
swift run --package-path macos SoraPointer check
```

以下命令会**实际替换系统指针**，试用第 8 组「双向调整」的动态效果 5 秒。按 `Control-C` 可提前恢复。

```sh
swift run --package-path macos SoraPointer trial 5 motion 8
```

`trial` 接受 1 至 60 秒。省略 `motion` 使用静态图，省略组号使用第 1 组「常用」。命令行试用固定为 48 pt、150% 和温和表情，不读取窗口中的勾选项。

</details>

<details>
<summary>构建双架构 DMG、校验与签名</summary>

开发工具需支持 `arm64` 和 `x86_64`。构建脚本会检查包内素材和签名，在 `macos/.build/` 生成测试镜像及校验文件。

```sh
sh macos/build-app.sh dmg
version=$(sh macos/build-app.sh version)
(cd macos/.build && shasum -a 256 -c "SoraPointer-$version-universal-local.dmg.sha256")
```

打包时，高清人物图转为无损 WebP，四档小图和符号 PNG 原样保留。动画记录相邻帧的像素差，再用 LZMA 无损压缩。[打包工具](macos/PackAssets.swift)会回读并对比像素，仓库原图保持不变。

只有 `sh macos/build-app.sh release` 会向 Apple 提交公证。使用前需在钥匙串中准备 `Developer ID Application` 证书和私钥，通过 `xcrun notarytool store-credentials` 保存公证凭据，再将证书全名和凭据名称分别设为 `DEVELOPER_ID` 和 `NOTARY_PROFILE`。脚本会附加并验证公证票据。正式签名与公证流程尚未实测。

</details>

<details>
<summary>GitHub Actions、版本号与发布草稿</summary>

推送到 `main` 或向其提交拉取请求（PR）时，按改动范围运行[清单与版本检查](.github/workflows/ci.yml)和 [macOS 编译与解码检查](.github/workflows/macos.yml)。日常检查不生成安装包。需要测试镜像时，有写入权限的协作者可在「macOS 构建」页面选择 **Run workflow**。

[VERSION](VERSION) 使用三段数字，例如 `0.1.0`。构建号默认取 Git 提交数，独立源码包默认用 `1`，可用 `SORA_BUILD_NUMBER` 指定正整数。本地构建预发布镜像的示例为 `SORA_TAG=v0.1.0-beta.1 sh macos/build-app.sh dmg`。

推送与 `VERSION` 一致的新标签（如 `v0.1.0`）时，[发布工作流](.github/workflows/release.yml)将测试镜像和校验文件附到 GitHub Release 草稿。带 `-alpha.N`、`-beta.N` 或 `-rc.N` 的标签会标为预发布，`N` 从 1 开始。已有草稿和发布记录不会被覆盖。

更新说明按已合并 PR 的[标签分类](.github/release.yml)生成。正式发布前需人工核对，补充直接推送到 `main` 的改动。

</details>

## 主题素材

### 静态指针

[静态清单](art/static/cursors.json)记录 38 种状态的图层和点击位置。[人物层](art/static/layers/portraits/)和[符号层](art/static/layers/symbols/)按 `layers` 从后往前叠放，得到[高清合成图](art/static/masters/)。

[成品 PNG](art/static/png/) 提供 32、48、64、96 像素四档。每档的 `hotspot` 是从图片左上角算起的点击位置，使用时请直接读取各档坐标。[傲娇版](art/tsundere/)沿用常规箭头的符号和点击位置。

### 动态指针

[动态清单](art/motion/motion.json)包含 39 套动画，其中 `tsundere` 是常规选择 `default` 的傲娇版本。[GIF](art/motion/gif/) 带预览底色，实际指针使用透明 WebP 图集。关闭动效时保留所选表情。

<details>
<summary>读取动画帧和四档点击坐标</summary>

两类图集均按从左到右、从上到下的顺序排成 12 列、10 行。每格一帧，每帧 50 毫秒，6 秒循环。

- `atlas` 指向[完整指针图集](art/motion/frames/)。每格 240 × 96 像素，四档方图顶端对齐。按 `sizes` 选择 32、48、64、96 像素，对应的 `offsets` 横向偏移分别为 0、32、80、144 像素。`hotspots` 以裁出的方图左上角为原点。
- `portraitAtlas` 指向[独立人物图集](art/motion/portraits/)。每格 192 × 144 像素，供单独缩放人物使用。39 套动画共用 27 张人物图集。等待和后台处理的风车仍从完整指针图集逐帧读取。

</details>

## 参与项目

欢迎[反馈问题或提出建议](https://github.com/L-1ngg/sora-pointer/issues/new/choose)。遇到遮挡、闪烁或点击偏移时，请注明指针名称、系统版本、指针大小、人物比例和屏幕倍率。提交改动前请阅读[贡献指南](.github/CONTRIBUTING.md)，涉及隐私或安全的问题请按[安全反馈指南](.github/SECURITY.md)私下联系。

## 许可

代码、脚本和技术配置采用 [MIT 许可证](LICENSE)。

角色插画、指针图像和动画适用[美术素材使用说明](art/LICENSE.md)。将这些素材移植到其他主题、对外分发或商用，需另行获得许可。

## 致谢

macOS 系统指针的实现参考了 [Naiwa Pointer](https://github.com/massbug/naiwa-pointer)。
