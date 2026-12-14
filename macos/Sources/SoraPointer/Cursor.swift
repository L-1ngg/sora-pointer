import AppKit
import ImageIO

struct CursorError: LocalizedError {
    let errorDescription: String?

    init(_ message: String) {
        errorDescription = message
    }
}

enum Role: String, CaseIterable, Identifiable {
    case `default`, pointer, text, wait

    var id: String { rawValue }

    var names: [String] {
        switch self {
        case .default: return ["com.apple.coregraphics.ArrowS", "com.apple.coregraphics.Arrow"]
        case .pointer: return ["com.apple.cursor.13"]
        case .text: return ["com.apple.coregraphics.IBeamS", "com.apple.coregraphics.IBeam"]
        case .wait: return ["com.apple.coregraphics.Wait"]
        }
    }
}

struct Bitmap: Codable, Equatable {
    private static let format = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
    let width: Int
    let height: Int
    let pixels: Data

    init(_ image: CGImage) throws {
        width = image.width
        height = image.height
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: Self.format), let buffer = context.data else {
            throw CursorError("无法读取指针像素")
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        pixels = Data(bytes: buffer, count: context.bytesPerRow * height)
    }

    init(stacking frames: [Bitmap]) {
        width = frames[0].width
        height = frames[0].height * frames.count
        var strip = Data(capacity: width * height * 4)
        for frame in frames { strip.append(frame.pixels) }
        pixels = strip
    }

    func image() throws -> CGImage {
        guard (1...16384).contains(width), (1...16384).contains(height), pixels.count == width * height * 4,
              let provider = CGDataProvider(data: pixels as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: Self.format), provider: provider,
                                  decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
            throw CursorError("指针位图数据不完整")
        }
        return image
    }
}

struct Cursor: Codable, Equatable {
    let size: CGSize
    let hotspot: CGPoint
    let frames: Int
    let duration: Double
    let images: [Bitmap]

    func preview() throws -> NSCursor {
        let image = NSImage(size: size)
        for bitmap in images {
            let representation = NSBitmapImageRep(cgImage: try bitmap.image())
            representation.size = size
            image.addRepresentation(representation)
        }
        return NSCursor(image: image, hotSpot: hotspot)
    }
}

struct Motion {
    struct Manifest: Decodable {
        struct State: Decodable {
            let atlas: String
            let variantOf: String?
            let hotspots: [String: [Int]]
        }
        let fps, frames, columns: Int
        let loop: Bool
        let cell, sizes, offsets: [Int]
        let states: [String: State]
    }

    static let interval = 1.0 / 20
    let previews: [NSCursor]
    let samples: [Int]
    let sampleInterval: Double
    private let frames: [Cursor]

    init(root: URL, manifest: Manifest, name: String, hotspots: [String: [Int]], base: Cursor) throws {
        guard manifest.loop, manifest.fps == 20, manifest.frames == 120, manifest.columns == 12,
              manifest.cell == [240, 96], manifest.sizes == [32, 48, 64, 96], manifest.offsets == [0, 32, 80, 144],
              let state = manifest.states[name], state.hotspots == hotspots,
              name != "tsundere" || state.variantOf == "default",
              let source = CGImageSourceCreateWithURL(root.appending(path: state.atlas) as CFURL, nil),
              let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil),
              sheet.width == manifest.columns * manifest.cell[0],
              sheet.height == manifest.frames / manifest.columns * manifest.cell[1] else {
            throw CursorError("\(name) 动画图集或点击坐标无效")
        }
        let decoded = try Bitmap(sheet).image()
        frames = try (0..<manifest.frames).map { index in
            let left = index % manifest.columns * manifest.cell[0]
            let top = index / manifest.columns * manifest.cell[1]
            let images = try base.images.map { image -> Bitmap in
                let side = image.width
                guard let slot = manifest.sizes.firstIndex(of: side),
                      let crop = decoded.cropping(to: CGRect(x: left + manifest.offsets[slot], y: top,
                                                            width: side, height: side)) else {
                    throw CursorError("\(name) 第 \(index + 1) 帧裁切失败")
                }
                return try Bitmap(crop)
            }
            return Cursor(size: base.size, hotspot: base.hotspot, frames: 1, duration: 0, images: images)
        }
        previews = try frames.map { try $0.preview() }
        let range: Range<Int>
        switch name {
        case "default", "pointer": range = 0..<60
        case "text": range = 30..<90
        case "wait": range = 0..<40
        default: range = 0..<120
        }
        samples = (0..<24).map { range.lowerBound + ($0 * range.count + 12) / 24 }
        sampleInterval = Double(Float(range.count) / Float(manifest.fps * samples.count))
    }

    func strip(compact: Bool) -> Cursor {
        let indices = compact ? samples : Array(frames.indices)
        let base = frames[0]
        let images = base.images.indices.map { density in
            Bitmap(stacking: indices.map { frames[$0].images[density] })
        }
        return Cursor(size: base.size, hotspot: base.hotspot, frames: indices.count,
                      duration: compact ? sampleInterval : Double(Float(Self.interval)), images: images)
    }

    func preview(at time: Double, compact: Bool) -> NSCursor {
        if compact { return previews[samples[Int(time / sampleInterval) % samples.count]] }
        return previews[Int(time / Self.interval) % previews.count]
    }
}

struct Theme {
    struct Item: Identifiable {
        let id: Role
        let label: String
        let cursor: Cursor
        let preview: NSCursor
        let motion: Motion?
    }

    private struct Manifest: Decodable {
        struct State: Decodable {
            struct Variant: Decodable {
                let file: String
                let hotspot: [Int]
            }
            let label: String
            let png: [String: Variant]
        }
        let hotspotOrigin: String
        let states: [String: State]
    }

    private let regular: [Item]
    private let alternate: Item

    func items(tsundere: Bool) -> [Item] {
        tsundere ? regular.map { $0.id == .default ? alternate : $0 } : regular
    }

    init(points: Int, scale: Int) throws {
        let root: URL
        if Bundle.main.bundleURL.pathExtension == "app", let resources = Bundle.main.resourceURL {
            root = resources
        } else {
            root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .appendingPathComponent("../../../art").standardizedFileURL
        }
        let data = try Data(contentsOf: root.appending(path: "static/cursors.json"))
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard manifest.hotspotOrigin == "top-left", [32, 48].contains(points), [1, 2].contains(scale) else {
            throw CursorError("不支持的指针尺寸或坐标原点")
        }
        let motionRoot = root.appending(path: "motion")
        let motionManifest = try? JSONDecoder().decode(Motion.Manifest.self, from: Data(contentsOf: motionRoot.appending(path: "motion.json")))
        func load(_ role: Role, tsundere: Bool = false) throws -> Item {
            guard let state = manifest.states[role.rawValue] else {
                throw CursorError("缺少状态 \(role.rawValue)")
            }
            let folder = root.appending(path: tsundere ? "tsundere" : "static")
            var hotspot = CGPoint.zero
            let images = try [1, 2].map { density -> Bitmap in
                let side = points * density
                guard let variant = state.png[String(side)], variant.hotspot.count == 2,
                      variant.hotspot.allSatisfy({ (0..<side).contains($0) }),
                      let source = CGImageSourceCreateWithURL(folder.appending(path: variant.file) as CFURL, nil),
                      let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
                      image.width == side, image.height == side else {
                    throw CursorError("\(state.label)的 \(side) px 素材或点击坐标无效")
                }
                if density == scale {
                    hotspot = CGPoint(x: CGFloat(variant.hotspot[0]) / CGFloat(scale),
                                      y: CGFloat(variant.hotspot[1]) / CGFloat(scale))
                }
                return try Bitmap(image)
            }
            let cursor = Cursor(size: CGSize(width: points, height: points), hotspot: hotspot,
                                frames: 1, duration: 0, images: images)
            let name = tsundere ? "tsundere" : role.rawValue
            let motion = motionManifest.flatMap {
                try? Motion(root: motionRoot, manifest: $0, name: name, hotspots: state.png.mapValues(\.hotspot), base: cursor)
            }
            return try Item(id: role, label: state.label, cursor: cursor, preview: cursor.preview(), motion: motion)
        }
        regular = try Role.allCases.map { try load($0) }
        alternate = try load(.default, tsundere: true)
    }
}
