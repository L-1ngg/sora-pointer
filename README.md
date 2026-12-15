# Sora Pointer · 穹指针

以春日野穹为主题的系统鼠标指针，面向 macOS、Windows 和 Linux 桌面。

已提供 38 种指针的动态和静态素材。macOS 版可构建本机测试用的 DMG 安装镜像。Windows 和 Linux 暂无安装包。

## macOS 菜单栏应用

### 安装、升级和卸载

应用的最低系统版本是 macOS 14。DMG 同时包含 Apple 芯片和 Intel 两种架构，目前只在 Apple 芯片的 Mac 上运行验证过。文件名带 `-local` 的版本使用本机临时签名，未通过 macOS 的分发安全检查，仅供本机测试。

1. 升级前先在旧版菜单栏停用主题并退出穹指针。如果上次异常退出，先恢复原指针。
2. 打开 DMG，把 `SoraPointer.app` 拖到同一窗口的 `Applications` 文件夹。弹出磁盘镜像，从「应用程序」打开穹指针。应用内已包含素材，无需源码或 Swift 开发工具。
3. 卸载前关闭「登录时启动」和「启动时启用主题」，停用主题，确认指针恢复后退出，再把应用移到废纸篓。若恢复失败，请保留应用和备份以便重试。

### 使用主题

1. **预览和选择**。首次启动时主题关闭。用「预览分组」或左右方向键切换 10 组、38 种指针。把指针移入圆环，点击可检查落点偏差。默认选中本机可替换的状态。如只想启用几项，先在「批量选择」里清空所有分组，再勾选需要的状态。禁止放下跟随禁止操作。
2. **调整外观**。默认使用 48 pt、150% 和温和动态表情。指针大小可选 32 或 48 pt。穹妹大小可选 100%、125%、150%、175%、200%，不改变符号大小和点击位置。横排和竖排文本最多放大到 125%，减少遮字。常规选择可切换温和或傲娇。应用会记住外观、勾选项和上次查看的分组。
3. **试用或启用**。「本组全局试用 30 秒」只替换当前分组中勾选的指针，到时恢复。「启用主题」会同时应用所有分组的选择，没有倒计时。关闭窗口后应用留在菜单栏。点击菜单栏的指针图标，选择「设置与预览…」可重新打开窗口。
4. **停用和恢复**。在菜单栏选择「停用主题并恢复原指针」，或在设置窗口点击「停用并恢复」、按 Esc。更改外观和勾选项前请先停用。正常退出也会恢复原指针。
5. **启动偏好**。「登录时启动」和「启动时启用主题」默认都关闭。前者由 macOS 管理，后者决定打开应用时是否直接应用上次选择。两项都打开时，登录后会尝试在后台启用主题。遇到未恢复的备份时会显示恢复入口，跳过自动启用。

若程序被强制结束，重新打开后点击「恢复原指针」。已安装到「应用程序」时也可从终端运行恢复命令。

```sh
/Applications/SoraPointer.app/Contents/MacOS/SoraPointer restore
```

从源码运行时可用 `swift run --package-path macos SoraPointer restore`。正在启用主题或试用时，其他进程不能接管备份。遇到外部程序改动，保留相关指针现状，冲突备份另存于 `~/Library/Application Support/SoraPointer/`。

### 兼容性

窗口预览使用 120 帧原版，6 秒循环。全局替换前，程序先检查能否原样恢复系统指针。动态模式依次尝试 120 帧、24 帧和对应静态图。全局替换依赖 macOS 私有接口，系统版本和应用自行绘制的指针会影响实际效果。

在 macOS 27.2.1 上实测，10 组中共 32 种状态可同时启用，支持静态和 24 帧动态。禁止放下与禁止操作共用一个系统指针。后台处理可显示蓝紫风车。另有 6 种状态仅在窗口预览，悬停在「仅窗口预览」上可查看原因。

- 等待的系统彩球有 30 帧，无法原样写回，试用时保留系统彩球。
- 手写、全向滚动、询问拖放方式、人员选择、位置选择尚未确认独立的系统指针。

窗口可见时缓存当前和上一次的预览组合。窗口隐藏后暂停预览，关闭时释放两组缓存。限时试用期间会保留当前组到试用结束。常驻期间切换预览分组不影响已应用的指针。

### 从源码构建

使用 Swift 5.9 或更高版本。打包 `.app` 和 DMG 还需要 WebP 编码工具 `cwebp`，可用 `brew install webp` 安装，或将适合本机架构的 `cwebp` 可执行文件放到 `macos/.build/tools/`。直接用 `swift run` 读取仓库原图和运行已打包的应用都不需要这个工具。

在仓库根目录运行以下命令可直接试用本机应用。

```sh
sh macos/build-app.sh
open macos/.build/SoraPointer.app
```

打包时将高清人物 PNG 转为无损 WebP，保留四档校准小图和符号 PNG。动画保留首帧，后续各帧记录与上一帧的像素差值，再用 LZMA 无损压缩。打包工具会回读并对比像素，原始素材和清单保持不变。应用在加载对应分组时还原动画，播放期间无需逐帧解压。

生成本机测试镜像时，使用支持两种架构的 macOS 开发工具。脚本在独立目录打包，检查包内素材和签名，输出 DMG 和 SHA-256 校验文件。可用校验文件确认镜像内容是否与构建时一致。

```sh
sh macos/build-app.sh dmg
cd macos/.build
shasum -a 256 -c SoraPointer-0.1.0-universal-local.dmg.sha256
```

正式分发需要钥匙串中可用的 `Developer ID Application` 证书和私钥，以及用 `xcrun notarytool store-credentials` 保存的公证凭据。将证书全名设为环境变量 `DEVELOPER_ID`，凭据名称设为 `NOTARY_PROFILE`，在仓库根目录运行 `sh macos/build-app.sh release`。只有该命令会向 Apple 提交镜像公证。通过后，脚本会将公证票据附加到 DMG，验证票据和系统分发检查，再输出不带 `-local` 的镜像及校验文件。此流程尚未用正式证书实测。

### 命令行检查

`macos/.build/SoraPointer.app/Contents/MacOS/SoraPointer check-assets` 检查完整指针和独立人物两种图集，无需连接图形桌面。打包 `.app` 和 DMG 时均自动执行。

开发时可用 `swift run --package-path macos SoraPointer check` 检查全部 39 套素材及各组的恢复能力，不替换系统指针。也可在 `check` 后指定人物比例，例如 `check 175`。

`swift run --package-path macos SoraPointer trial 5 motion 8` 会实际试用第 8 组「双向调整」的动态指针 5 秒。组号与窗口的 1–10 一致，省略时使用「常用」。省略 `motion` 则试用静态指针。可用 Control-C 提前恢复。

## 动态指针

[温和探头](art/motion/gif/default.gif) · [傲娇偷看](art/motion/gif/tsundere.gif) · [抱兔熟睡](art/motion/gif/wait.gif) · [全部动图预览](art/motion/gif/) · [动态清单](art/motion/motion.json)

- 按静态指针的状态名读取清单。`tsundere` 是 `default` 的傲娇备选，两版共用点击位置。关闭动效或平台不支持动画时，使用对应版本的静态 PNG。
- 每套动效有 120 帧，每帧 50 毫秒，6 秒循环。`gif` 带背景，仅供预览。制作指针时使用 `atlas` 指向的[透明 WebP 帧图集](art/motion/frames/)。
- 每张图集按从左到右、从上到下的顺序排成 12 列、10 行。每格 240 × 96 像素，四档方图顶端对齐。按 `sizes` 选择 32、48、64、96 像素，从格内对应的 `offsets` 横向偏移 0、32、80、144 像素处裁取。`hotspots` 中的坐标以裁出的方图左上角为原点。
- 独立放大人物时，按 `portraitAtlas` 读取[透明人物图集](art/motion/portraits/)。排列和帧率与完整图集相同，每格 `portraitCell` 为 192 × 144 像素，只含一张人物帧。39 套素材共用 27 张人物图集。等待和后台处理的旋转风车仍从各自的完整图集逐帧读取。

## 静态指针

[查看 38 种状态](art/static/overview.png) · [查看 24 张人物原画](art/portraits.png) · [查看图层顺序和点击坐标](art/static/cursors.json)

- [人物原画](art/portraits/)为 1320 × 1320 的居中透明 PNG。[人物层](art/static/layers/portraits/)已按指针位置调整大小和布局，按配置中的 `layers` 顺序与[指针符号](art/static/layers/symbols/)从后往前叠放，得到[高清合成图](art/static/masters/)。
- [方形 PNG](art/static/png/) 提供 32、48、64、96 像素四档。每档的 `hotspot` 表示实际点击位置，坐标从对应图片左上角开始计算。
- 常规选择默认用[温和探头](art/static/masters/default.png)。选用[傲娇探头](art/tsundere/masters/default.png)时，按相同相对路径使用 [art/tsundere/](art/tsundere/) 中的人物层、高清图和四档小图，箭头与点击坐标通用。
