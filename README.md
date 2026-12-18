<h1 align="center">Sora Pointer · 穹指针</h1>

<p align="center">春日野穹主题的 macOS 动态鼠标指针</p>

<p align="center">
  <a href="https://github.com/L-1ngg/sora-pointer/actions/workflows/ci.yml"><img alt="素材与脚本检查" src="https://github.com/L-1ngg/sora-pointer/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <a href="https://github.com/L-1ngg/sora-pointer/actions/workflows/macos.yml"><img alt="macOS 构建" src="https://github.com/L-1ngg/sora-pointer/actions/workflows/macos.yml/badge.svg?branch=main"></a>
</p>

<p align="center">
  <a href="#安装"><strong>安装</strong></a> ·
  <a href="#使用">使用</a> ·
  <a href="#恢复原指针">恢复原指针</a> ·
  <a href="#从源码构建">从源码构建</a> ·
  <a href="https://github.com/L-1ngg/sora-pointer/issues/new/choose">问题反馈</a>
</p>

<p align="center">
  <a href="art/motion/gif/default.gif"><img src="art/static/png/96/default.png" width="88" alt="常规选择"></a>
  <a href="art/motion/gif/pointer.gif"><img src="art/static/png/96/pointer.png" width="88" alt="链接选择"></a>
  <a href="art/motion/gif/text.gif"><img src="art/static/png/96/text.png" width="88" alt="文本选择"></a>
  <a href="art/motion/gif/ew-resize.gif"><img src="art/static/png/96/ew-resize.png" width="88" alt="水平调整"></a>
  <a href="art/motion/gif/zoom-in.gif"><img src="art/static/png/96/zoom-in.png" width="88" alt="放大"></a>
  <a href="art/motion/gif/progress.gif"><img src="art/static/png/96/progress.png" width="88" alt="后台处理"></a>
</p>

<p align="center">
  <sub>点击图标看动画 · <a href="art/static/overview.png">全套 38 种指针</a> · <a href="art/motion/gif/">GIF 预览</a> · <a href="art/portraits.png">角色一览</a></sub>
</p>

## 安装

支持 **macOS 14 及以上**，目前只在 Apple Silicon 上实测过。Windows 和 Linux 暂未适配。

目前还没有发布安装包。装好 Swift 5.9 或更高版本后，下载并解压源码，或用 Git 克隆仓库。在项目根目录运行下面的命令就能试用。

```sh
swift run --package-path macos SoraPointer
```

想把穹指针放进「应用程序」文件夹，可以[从源码构建独立的 `.app`](#从源码构建)。

<details>
<summary>已有 DMG 测试包，怎么安装？</summary>

维护者手动打包后，登录 GitHub，在 [macOS 构建](https://github.com/L-1ngg/sora-pointer/actions/workflows/macos.yml) 对应运行记录的 **Artifacts** 下可以下载 `SoraPointer-macOS-…` 压缩包。测试包保留 7 天，日常编译检查不会生成安装包。

带 `-local` 后缀的测试包使用临时签名，未经 Apple 公证，首次打开可能被系统拦截。升级前请先停用旧主题，确认指针恢复后退出旧版。

解压后，在 DMG 和校验文件所在的目录运行以下命令。

```sh
shasum -a 256 -c *.dmg.sha256
```

确认输出 `OK` 后再打开 DMG，把 `SoraPointer.app` 拖进「应用程序」并启动。校验失败时请停止安装，按[安全反馈说明](.github/SECURITY.md)联系维护者。

</details>

## 使用

刚打开时不会自动改指针，可以先拿「常用」组试手：

- **预览与落点**：左右方向键切换 10 个分组，把鼠标移进圆环、点一下圆心就能确认点击落点准不准。
- **30 秒试用**：点「本组全局试用 30 秒」只替换当前分组里勾上的项，到时间自动恢复，也可以按 `Esc` 提前结束。
- **全局启用**：点「启用主题」把所有分组的勾选项一起生效（默认全选本机支持的状态；只想换几个的话，先在「批量选择」里清空再单独勾）。

关掉设置窗口不影响主题生效，想调整时从菜单栏图标点「设置与预览…」就行。改动外观或勾选项前需要先停用主题。

| 选项 | 默认 | 说明 |
| --- | --- | --- |
| 指针大小 | 48 pt | 32 / 48 pt |
| 穹妹大小 | 150% | 100%–200%（步进 25%，横/竖文本上限 125%）；只缩放角色，不影响指针本体和落点 |
| 常规表情 | 温和 | [温和探头](art/motion/gif/default.gif) / [傲娇偷看](art/motion/gif/tsundere.gif)，仅作用于常规箭头 |
| 指针模式 | 动态 | 动态 / 静态 |

偏好设置会自动保存。「登录时启动」和「启动时启用主题」默认关闭；两项都开的话，开机登录会自动启用上次的选择（如果上次异常退出留了备份，会先提醒恢复）。

## 恢复原指针

日常停用直接点菜单栏的「停用主题并恢复原指针」或窗口里的「停用并恢复」（试用中显示为「结束试用并恢复」）。正常退出应用时也会自动恢复。

### 异常退出后恢复

如果应用意外崩溃或被强杀，重新打开点「恢复原指针」即可，也可以直接在终端跑一条命令：

```sh
/Applications/SoraPointer.app/Contents/MacOS/SoraPointer restore
```

源码运行的话，在仓库根目录执行 `swift run --package-path macos SoraPointer restore`。（如果后台还有另一个穹指针实例开着，直接从那个实例停用就行。）

**卸载前**记得先关掉开机自启、停用主题并确认指针恢复正常，再删应用。万一恢复失败，先别删应用和 `~/Library/Application Support/SoraPointer/` 里的备份。

## 常见问题

### 为什么能预览 38 种指针，实际只能勾一部分？

全局替换走的是 macOS 私有接口，启用前程序会先检查每个系统指针能不能无损还原，还原不了的就只开放窗口预览（鼠标悬停在「仅窗口预览」上能看具体原因）。另外，部分自绘光标的软件可能会继续显示自己的样式。

以 macOS 27.2.1 实测为例，目前有 **32 种状态可以同时启用**，其余情况如下（不同系统版本以本机检测为准）：

- 手写、全向滚动、询问拖放方式、人员选择、位置选择：目前仅支持窗口预览。
- 等待彩球：系统自带彩球有 30 帧，暂不支持无损还原，所以保留原样；后台处理仍会正常显示[蓝紫风车](art/motion/gif/progress.gif)。
- 禁止放下与禁止操作：共用同一个系统指针，勾选「禁止操作」会一并生效。

### 为什么桌面上的动效和窗口预览不太一样？

窗口预览默认按原片跑（120 帧 / 6 秒）。写进系统时，程序会优先尝试 120 帧，系统不接的话就按 24 帧 → 静态图逐级回退（在测试机上实际跑的是 24 帧）。启用主题后，预览卡片也会切到系统实际生效的那一档。

### 唤醒或外接显示器后，菜单栏出现警告图标怎么办？

休眠唤醒、切用户或显示器配置变动时，应用会自动巡检一次已启用的指针（平时不轮询，也可以随时在菜单栏点「检查指针状态」）。如果发现异常：

| 状态 | 怎么处理 |
| --- | --- |
| 已还原 | 核对列表后点「重新应用已还原的 … 项」，只补回被系统重置的指针，不动最初的备份 |
| 外部改动 | 检测到其他软件改过指针时会主动避让；恢复时若冲突，会在备份目录另存一份记录 |
| 检查 / 写入失败 | 悬停看具体报错，等桌面稳定后再重新检查 |
| 备份异常 | 先别退出应用，直接点「停用并恢复」用内存记录还原；失败的话保留进程重试 |

外接屏让主屏倍率在 1× 和 2× 间切换时，已启用的指针不会自动改落点，想按新倍率重算的话先停用再启用即可。另外 30 秒试用倒计时会算上休眠时间，试用期间不提供重新应用。

## 从源码构建

[直接运行](#安装)会读取仓库里的 `art/` 素材。要构建自带素材的独立应用，还需要安装 `cwebp`（`brew install webp`，也可以把可执行文件放进 `macos/.build/tools/`）。在仓库根目录运行以下命令。

```sh
sh macos/build-app.sh
open macos/.build/SoraPointer.app
```

生成的 `macos/.build/SoraPointer.app` 可以单独复制到「应用程序」文件夹。

<details>
<summary>命令行检查与限时试用</summary>

下面两条检查命令不会动系统指针：`check-assets` 只校验素材和动画解码（无头环境也能跑），`check` 会顺带测试当前系统对指针恢复的支持情况，支持传人物比例（比如 `check 175`）：

```sh
swift run --package-path macos SoraPointer check-assets
swift run --package-path macos SoraPointer check
```

需要快速实测全局替换时，可以用 `trial` 临时试用（**会实际修改系统指针**，按 `Control-C` 随时提前恢复）。下面这句是试用第 8 组「双向调整」的动态效果 5 秒：

```sh
swift run --package-path macos SoraPointer trial 5 motion 8
```

时长支持 1–60 秒；省掉 `motion` 就是静态模式，省掉组号默认测第 1 组「常用」。命令行试用固定使用 48 pt / 150% / 温和表情，不读界面里的勾选项。

</details>

<details>
<summary>打双架构 DMG、签名与公证</summary>

在支持 `arm64` 和 `x86_64` 的开发环境下，可以直接打出双架构测试镜像和校验文件（产物在 `macos/.build/`）：

```sh
sh macos/build-app.sh dmg
version=$(sh macos/build-app.sh version)
(cd macos/.build && shasum -a 256 -c "SoraPointer-$version-universal-local.dmg.sha256")
```

打包时，[PackAssets.swift](macos/PackAssets.swift) 会把高清人物层转成无损 WebP，动画按相邻帧差值 + LZMA 无损压缩，并回读比对像素（四档小图和符号 PNG 原样打包，不改仓库源文件）。

正式发布用 `sh macos/build-app.sh release` 才会走 Apple 公证（该流程暂未实测）。需要提前在钥匙串配好 `Developer ID Application` 证书，并用 `xcrun notarytool store-credentials` 存好凭据，运行前设置环境变量 `DEVELOPER_ID` 和 `NOTARY_PROFILE`。

</details>

<details>
<summary>GitHub Actions 与版本发布</summary>

推送或提 PR 到 `main` 时，会按改动路径触发[素材与版本检查](.github/workflows/ci.yml)和 [macOS 编译检查](.github/workflows/macos.yml)。有仓库写入权限的维护者可以在「macOS 构建」页面点 **Run workflow** 打包 DMG。

版本号维护在 [VERSION](VERSION)（如 `0.1.0`）。构建号默认取 Git 提交数，源码压缩包无 Git 历史时回退为 `1`，也可用 `SORA_BUILD_NUMBER` 手动覆盖。本地打预发布包示例：`SORA_TAG=v0.1.0-beta.1 sh macos/build-app.sh dmg`。

推送和 `VERSION` 对应的标签（如 `v0.1.0`）会触发[发布工作流](.github/workflows/release.yml)，自动把镜像和校验文件挂到 GitHub Release 草稿里（不会覆盖已有草稿或发布；带 `-alpha.N` / `-beta.N` / `-rc.N` 的标签会标成预发布，`N` 从 1 起）。更新日志按合并 PR 的[标签规则](.github/release.yml)生成，直接推 `main` 的改动发版前人工补一下即可。

</details>

## 主题素材

### 静态指针

- 清单：[art/static/cursors.json](art/static/cursors.json)，记录了 38 种状态的图层顺序和点击坐标。
- 合成方式：将[人物层](art/static/layers/portraits/)和[符号层](art/static/layers/symbols/)按 `layers` 从后往前叠加，生成[高清合成图](art/static/masters/)。
- 成品图：[art/static/png/](art/static/png/) 包含 32、48、64、96 px 四档 PNG，每档都有单独校准的 `hotspot`（以左上角为原点）。[傲娇版](art/tsundere/)复用常规箭头的符号和落点。

### 动态指针

[art/motion/motion.json](art/motion/motion.json) 里有 39 套动画（`tsundere` 是 `default` 的傲娇变体）。[GIF 目录](art/motion/gif/)带预览底色，实际运行读取的是透明 WebP 图集；切到静态模式时也会保留选中的表情。

<details>
<summary>图集布局与裁切参数</summary>

两种图集都是 12 列 × 10 行（从左到右、从上到下共 120 帧，每帧 50 ms，6 秒一循环）：

- `atlas`（[完整指针图集](art/motion/frames/)）：单格 240 × 96 px，32 / 48 / 64 / 96 四档方图顶端对齐，横向 `offsets` 依次为 `0`、`32`、`80`、`144` px，`hotspots` 以各档裁切后的左上角为原点。
- `portraitAtlas`（[独立人物图集](art/motion/portraits/)）：单格 192 × 144 px，用于独立缩放穹妹（39 套动画共用 27 张）。等待和后台处理的风车直接从完整指针图集逐帧读取。

</details>

## 反馈与贡献

- 提 Bug 或建议：[新建 Issue](https://github.com/L-1ngg/sora-pointer/issues/new/choose)（如果是指针遮挡、闪烁或落点偏移，选对应模板填好指针名和显示倍率即可）
- 提交 PR：参考[贡献指南](.github/CONTRIBUTING.md)
- 安全或隐私问题请按[私密反馈说明](.github/SECURITY.md)联系维护者，别把细节贴进普通 Issue。

## 许可

穹指针是以《缘之空》中的春日野穹为主题的非官方同人作品，出于个人兴趣制作，与原作方无关。角色及原作相关权利归各自的权利人所有。

- 代码、脚本及配置：[MIT License](LICENSE)
- 角色插画、指针图像与动画不适用 MIT 许可证。素材来源和使用范围见[美术素材使用说明](art/LICENSE.md)。

## 致谢

macOS 系统指针替换的实现参考了 [Naiwa Pointer](https://github.com/massbug/naiwa-pointer)。
