# Sora Pointer · 穹指针

以春日野穹为主题的系统鼠标指针，面向 macOS、Windows 和 Linux 桌面。

已提供 38 种指针的动态和静态素材，尚无可安装的主题包。

## macOS 动态与静态试用版

使用 macOS 14 或更高版本和 Swift 5.9 或更高版本，在仓库根目录运行以下命令。构建脚本只生成供本机试用的应用，无需安装。

```sh
sh macos/build-app.sh
open macos/.build/SoraPointer.app
```

1. 用「预览分组」或左右方向键切换 10 组、38 种指针。常规选择有「温和」和「傲娇」两版，共 39 套静态和动态素材。把鼠标移入圆环试用，点击后查看落点相对圆心的偏差。
2. 默认使用 48 pt、150% 人物和温和动态表情。「指针大小」可选 32 或 48 pt。「穹妹大小」可选 100%、125%、150%、175%、200%，只调整人物，符号大小和点击位置保持不变。100% 显示原版。为减少遮字，横排和竖排文本的人物都向右让位，最多放大到 125%。
3. 选中一组，查看卡片上的「可全局试用」或「仅窗口预览」。将鼠标停在「仅窗口预览」上可查看原因。点击「本组全局试用 30 秒」后，可切换到其他应用体验本组指针。其余组保持原样。
4. 点击「立即恢复」、按 Esc 或正常退出均可提前恢复。若程序被强制结束，重新打开后点击「恢复原指针」，或运行 `swift run --package-path macos SoraPointer restore`。试用期间被其他程序改动的指针会保留，冲突备份存放在 `~/Library/Application Support/SoraPointer/`。

窗口预览使用 120 帧原版，6 秒循环。全局试用前，程序先检查能否原样恢复系统指针。动态模式依次尝试 120 帧、24 帧和对应静态图。全局替换依赖 macOS 私有接口，系统版本和应用自行绘制的指针会影响实际效果。

在 macOS 27.2.1 上实测，10 组中共 32 种状态可全局试用，支持静态和 24 帧动态。禁止放下与禁止操作共用一个系统指针。后台处理可显示蓝紫风车。另有 6 种状态仅在窗口预览。

- 等待的系统彩球有 30 帧，无法原样写回，试用时保留系统彩球。
- 手写、全向滚动、询问拖放方式、人员选择、位置选择尚未确认独立的系统指针。

切换分组或大小时，应用在后台合成这一组的静态和动态指针，保留表情和动效设置。应用缓存当前和上一次的分组与尺寸组合，来回切换可以直接复用。全局试用期间先恢复原指针再更改设置。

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
