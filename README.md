# Sora Pointer · 穹指针

以春日野穹为主题的系统鼠标指针，面向 macOS、Windows 和 Linux 桌面。

已提供 38 种指针的动态和静态素材，尚无可安装的主题包。

## 动态指针

[温和探头](art/motion/gif/default.gif) · [傲娇偷看](art/motion/gif/tsundere.gif) · [抱兔熟睡](art/motion/gif/wait.gif) · [全部动图预览](art/motion/gif/) · [动态清单](art/motion/motion.json)

- 按静态指针的状态名读取清单。`tsundere` 是 `default` 的傲娇备选，两版共用点击位置。关闭动效或平台不支持动画时，使用对应版本的静态 PNG。
- 每套动效有 120 帧，每帧 50 毫秒，6 秒循环。`gif` 带背景，仅供预览。制作指针时使用 `atlas` 指向的[透明 WebP 帧图集](art/motion/frames/)。
- 每张图集按从左到右、从上到下的顺序排成 12 列、10 行。每格 240 × 96 像素，四档方图顶端对齐。按 `sizes` 选择 32、48、64、96 像素，从格内对应的 `offsets` 横向偏移 0、32、80、144 像素处裁取。`hotspots` 中的坐标以裁出的方图左上角为原点。

## 静态指针

[查看 38 种状态](art/static/overview.png) · [查看 24 张人物原画](art/portraits.png) · [查看图层顺序和点击坐标](art/static/cursors.json)

- [人物原画](art/portraits/)为 1320 × 1320 的居中透明 PNG。[人物层](art/static/layers/portraits/)已按指针位置调整大小和布局，按配置中的 `layers` 顺序与[指针符号](art/static/layers/symbols/)从后往前叠放，得到[高清合成图](art/static/masters/)。
- [方形 PNG](art/static/png/) 提供 32、48、64、96 像素四档。每档的 `hotspot` 表示实际点击位置，坐标从对应图片左上角开始计算。
- 常规选择默认用[温和探头](art/static/masters/default.png)。选用[傲娇探头](art/tsundere/masters/default.png)时，按相同相对路径使用 [art/tsundere/](art/tsundere/) 中的人物层、高清图和四档小图，箭头与点击坐标通用。
