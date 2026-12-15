import json
import struct
from pathlib import Path


art = Path(__file__).resolve().parents[2] / "art"
static = json.loads((art / "static/cursors.json").read_text(encoding="utf-8"))
motion = json.loads((art / "motion/motion.json").read_text(encoding="utf-8"))
sizes = [32, 48, 64, 96]


def require(valid, message):
    if not valid:
        raise SystemExit(message)


def check_image(path, expected):
    with path.open("rb") as image:
        header = image.read(32)
    if path.suffix == ".png" and header.startswith(b"\x89PNG\r\n\x1a\n") and header[12:16] == b"IHDR":
        dimensions = struct.unpack(">II", header[16:24])
    elif path.suffix == ".webp" and header[:4] == b"RIFF" and header[8:12] == b"WEBP":
        codec = header[12:16]
        if codec == b"VP8L" and header[20] == 0x2F:
            packed = int.from_bytes(header[21:25], "little")
            dimensions = ((packed & 0x3FFF) + 1, ((packed >> 14) & 0x3FFF) + 1)
        elif codec == b"VP8X":
            dimensions = tuple(int.from_bytes(header[start:start + 3], "little") + 1 for start in (24, 27))
        elif codec == b"VP8 ":
            dimensions = tuple(value & 0x3FFF for value in struct.unpack("<HH", header[26:30]))
        else:
            raise SystemExit(f"{path} 的 WebP 文件头无效")
    else:
        raise SystemExit(f"{path} 的图片格式无效")
    require(dimensions == tuple(expected), f"{path} 尺寸为 {dimensions}，应为 {expected}")


def check_hotspot(name, point, bounds):
    require(len(point) == 2 and all(type(value) is int and 0 <= value < limit
                                   for value, limit in zip(point, bounds)), f"{name} 点击位置越界 {point}")


require(static["sizePx"] == sizes and static["canvas"] == [1200, 900], "静态画布或尺寸档位不符")
require(static["hotspotOrigin"] == "top-left" and static["layerOrder"] == "back-to-front",
        "点击坐标原点或图层顺序不符")
for key, expected in {
    "fps": 20, "frames": 120, "loop": True, "columns": 12, "sizes": sizes,
    "cell": [240, 96], "portraitCell": [192, 144], "offsets": [0, 32, 80, 144],
}.items():
    require(motion[key] == expected and type(motion[key]) is type(expected), f"动画参数 {key} 应为 {expected}")

states = static["states"]
animations = motion["states"]
require(len(states) == 38 and "tsundere" not in states, "静态清单应包含 38 种基础状态")
require(set(animations) == set(states) | {"tsundere"}, "动态清单与静态状态不一致")
require(animations["tsundere"]["variantOf"] == "default", "傲娇版应共用常规选择的点击位置")
check_image(art / "portraits/peek.png", (1320, 1320))

atlases = set()
for name, animation in animations.items():
    base = "default" if name == "tsundere" else name
    state = states[base]
    root = art / ("tsundere" if name == "tsundere" else "static")
    check_image(root / state["master"], static["canvas"])
    check_hotspot(name, state["hotspot"], static["canvas"])
    layers = state["layers"]
    require(any(layer.startswith("layers/portraits/") for layer in layers)
            and any(layer.startswith("layers/symbols/") for layer in layers), f"{name} 缺少人物或符号")
    for layer in layers:
        folder = art / "static" if layer.startswith("layers/symbols/") else root
        check_image(folder / layer, static["canvas"])
    require(set(state["png"]) == set(animation["hotspots"]) == set(map(str, sizes)), f"{name} 档位不符")
    for size in sizes:
        variant = state["png"][str(size)]
        check_image(root / variant["file"], (size, size))
        check_hotspot(f"{name} {size}px", variant["hotspot"], (size, size))
        require(variant["hotspot"] == animation["hotspots"][str(size)], f"{name} {size}px 动静态点击位置不同")
    require((art / "motion" / animation["gif"]).is_file(), f"{name} 缺少 GIF 预览")
    for field, cell in (("atlas", "cell"), ("portraitAtlas", "portraitCell")):
        width, height = motion[cell]
        atlas = art / "motion" / animation[field]
        check_image(atlas, (width * motion["columns"], height * (motion["frames"] // motion["columns"])))
        atlases.add(atlas)

print(f"{len(states)} 种指针，{len(animations)} 套动画，{len(animations) * len(sizes)} 张小图，"
      f"{len(atlases)} 张图集的尺寸与清单检查通过。")
