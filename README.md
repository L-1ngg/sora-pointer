# Sora Pointer · 穹指针

以春日野穹为主题的系统鼠标指针，面向 macOS、Windows 和 Linux 桌面。

项目处于设计阶段，尚无可安装的主题包。

## 静态指针

[查看 38 种状态](art/static/overview.png) · [查看 24 张人物原画](art/portraits.png) · [查看图层顺序和点击坐标](art/static/cursors.json)

- [人物原画](art/portraits/)为 1320 × 1320 的居中透明 PNG。[人物层](art/static/layers/portraits/)已按指针位置调整大小和布局，按配置中的 `layers` 顺序与[指针符号](art/static/layers/symbols/)从后往前叠放，得到[高清合成图](art/static/masters/)。
- [方形 PNG](art/static/png/) 提供 32、48、64、96 像素四档。每档的 `hotspot` 表示实际点击位置，坐标从对应图片左上角开始计算。
- 常规选择默认用[温和探头](art/static/masters/default.png)。选用[傲娇探头](art/tsundere/masters/default.png)时，按相同相对路径使用 [art/tsundere/](art/tsundere/) 中的人物层、高清图和四档小图，箭头与点击坐标通用。
