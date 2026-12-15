import CryptoKit
import Foundation
import ImageIO

@main
struct PackAssets {
    let source = URL(fileURLWithPath: "../art", isDirectory: true)
    let destination: URL
    let encoder: URL

    static func main() {
        do {
            let packer = PackAssets(destination: URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true),
                                    encoder: URL(fileURLWithPath: CommandLine.arguments[2]))
            print("正在转换高清人物图并检查像素…")
            try packer.pack("static/cursors.json")
            print("正在压缩动画图集并逐帧检查还原结果…")
            try packer.pack("motion/motion.json")
        } catch {
            FileHandle.standardError.write(Data("素材打包失败：\(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }

    func pack(_ path: String) throws {
        let data = try Data(contentsOf: source.appending(path: path))
        guard var manifest = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              var states = manifest["states"] as? [String: [String: Any]] else {
            throw CursorError("无法读取 \(path)")
        }
        for (name, var state) in states {
            if path == "static/cursors.json" {
                guard let layers = state["layers"] as? [String] else { throw CursorError("\(name) 缺少图层") }
                state["layers"] = try layers.map { layer in
                    guard layer.hasPrefix("layers/portraits/") else { return layer }
                    try autoreleasepool {
                        try portrait("static/\(layer)")
                        if name == "default" { try portrait("tsundere/\(layer)") }
                    }
                    return (layer as NSString).deletingPathExtension + ".webp"
                }
            } else {
                for key in ["atlas", "portraitAtlas"] {
                    guard let file = state[key] as? String else { throw CursorError("\(name) 缺少 \(key)") }
                    let output = (file as NSString).deletingPathExtension + ".delta"
                    let target = destination.appending(path: "motion/\(output)")
                    if !FileManager.default.fileExists(atPath: target.path) {
                        try autoreleasepool {
                            try atlas(source.appending(path: "motion/\(file)"), target, portrait: key == "portraitAtlas")
                        }
                    }
                    state[key] = output
                }
            }
            states[name] = state
        }
        manifest["states"] = states
        try JSONSerialization.data(withJSONObject: manifest, options: [.sortedKeys, .withoutEscapingSlashes])
            .write(to: destination.appending(path: path))
    }

    func bitmap(_ url: URL, width: Int, height: Int) throws -> Bitmap {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width == width, image.height == height else {
            throw CursorError("图片无效或尺寸不符：\(url.path)")
        }
        return try Bitmap(image)
    }

    func portrait(_ path: String) throws {
        let input = source.appending(path: path)
        let target = destination.appending(path: path).deletingPathExtension().appendingPathExtension("webp")
        guard !FileManager.default.fileExists(atPath: target.path) else { return }
        let process = try Process.run(encoder, arguments: ["-quiet", "-lossless", "-exact", "-m", "6", "-q", "100",
                                                           input.path, "-o", target.path])
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              try bitmap(input, width: 1200, height: 900) == bitmap(target, width: 1200, height: 900) else {
            throw CursorError("人物图无损转换失败：\(path)")
        }
    }

    func atlas(_ input: URL, _ target: URL, portrait: Bool) throws {
        let width = portrait ? 192 : 240, height = portrait ? 144 : 96
        let original = try bitmap(input, width: width * Motion.columns, height: height * (Motion.frameCount / Motion.columns))
        var pixels = original.pixels
        try Bitmap.transformFrames(&pixels, cellWidth: width, cellHeight: height, encoding: true)
        let compressed = try (pixels as NSData).compressed(using: .lzma) as Data
        try (Data(SHA256.hash(data: compressed)) + compressed).write(to: target)
        guard try Bitmap(delta: target, cellWidth: width, cellHeight: height) == original else {
            throw CursorError("动画还原后像素不一致：\(input.path)")
        }
    }
}
