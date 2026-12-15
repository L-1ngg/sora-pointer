import AppKit
import Compression
import CryptoKit
import ImageIO

struct CursorError: LocalizedError {
    let errorDescription: String?

    init(_ message: String) {
        errorDescription = message
    }
}

private final class CoreCursor: NSCursor {
    var number = 0

    @objc dynamic func _coreCursorType() -> Int { number }
}

enum Role: String, CaseIterable, Identifiable, Codable, Sendable {
    case `default`, pointer, text, wait
    case verticalText = "vertical-text", handwriting, crosshair, cell
    case grab, grabbing, move, allScroll = "all-scroll"
    case copy, alias, contextMenu = "context-menu", ask = "dnd-ask"
    case help, person, pin
    case progress, notAllowed = "not-allowed", noDrop = "no-drop"
    case zoomIn = "zoom-in", zoomOut = "zoom-out", column = "col-resize", row = "row-resize"
    case horizontal = "ew-resize", vertical = "ns-resize", nwse = "nwse-resize", nesw = "nesw-resize"
    case west = "w-resize", east = "e-resize", north = "n-resize", south = "s-resize"
    case northWest = "nw-resize", southEast = "se-resize", northEast = "ne-resize", southWest = "sw-resize"

    var id: String { rawValue }
    var setting: Role { self == .noDrop ? .notAllowed : self }

    private var systemNumber: Int? {
        switch self {
        case .alias: return 2
        case .notAllowed, .noDrop: return 3
        case .progress: return 4
        case .copy: return 5
        case .grabbing: return 11
        case .grab: return 12
        case .pointer: return 13
        case .column: return 19
        case .crosshair: return 20
        case .row: return 23
        case .contextMenu: return 24
        case .verticalText: return 26
        case .east: return 27
        case .horizontal: return 28
        case .northEast: return 29
        case .nesw: return 30
        case .north: return 31
        case .vertical: return 32
        case .northWest: return 33
        case .nwse: return 34
        case .southEast: return 35
        case .south: return 36
        case .southWest: return 37
        case .west: return 38
        case .move: return 39
        case .help: return 40
        case .cell: return 41
        case .zoomIn: return 42
        case .zoomOut: return 43
        case .default, .text, .wait, .handwriting, .allScroll, .ask, .person, .pin: return nil
        }
    }

    var names: [String] {
        switch self {
        case .default: return ["com.apple.coregraphics.ArrowS", "com.apple.coregraphics.Arrow"]
        case .text: return ["com.apple.coregraphics.IBeamS", "com.apple.coregraphics.IBeam"]
        case .wait: return ["com.apple.coregraphics.Wait"]
        default: return systemNumber.map { ["com.apple.cursor.\($0)"] } ?? []
        }
    }

    var systemCursor: NSCursor? {
        #if compiler(>=6.0)
        if #available(macOS 15, *) {
            switch self {
            case .zoomIn: return .zoomIn
            case .zoomOut: return .zoomOut
            case .column: return .columnResize
            case .row: return .rowResize
            case .horizontal: return .frameResize(position: .right, directions: .all)
            case .vertical: return .frameResize(position: .top, directions: .all)
            case .nwse: return .frameResize(position: .topLeft, directions: .all)
            case .nesw: return .frameResize(position: .topRight, directions: .all)
            case .west: return .frameResize(position: .left, directions: .outward)
            case .east: return .frameResize(position: .right, directions: .outward)
            case .north: return .frameResize(position: .top, directions: .outward)
            case .south: return .frameResize(position: .bottom, directions: .outward)
            case .northWest: return .frameResize(position: .topLeft, directions: .outward)
            case .southEast: return .frameResize(position: .bottomRight, directions: .outward)
            case .northEast: return .frameResize(position: .topRight, directions: .outward)
            case .southWest: return .frameResize(position: .bottomLeft, directions: .outward)
            default: break
            }
        }
        #endif
        switch self {
        case .default: return .arrow
        case .text: return .iBeam
        case .pointer: return .pointingHand
        case .verticalText: return .iBeamCursorForVerticalLayout
        case .crosshair: return .crosshair
        case .grab: return .openHand
        case .grabbing: return .closedHand
        case .copy: return .dragCopy
        case .alias: return .dragLink
        case .contextMenu: return .contextualMenu
        case .notAllowed, .noDrop: return .operationNotAllowed
        default:
            guard let systemNumber, NSCursor.instancesRespond(to: #selector(CoreCursor._coreCursorType)) else {
                return nil
            }
            let cursor = CoreCursor()
            cursor.number = systemNumber
            return cursor
        }
    }
}

enum CursorGroup: String, CaseIterable {
    case common = "常用", editing = "文本与绘制", moving = "抓取与移动", dragging = "拖放与菜单"
    case selection = "辅助选择", processing = "处理与限制", zoom = "缩放与行列"
    case axes = "双向调整", edges = "窗口边缘", corners = "窗口四角"

    var roles: [Role] {
        switch self {
        case .common: return [.default, .pointer, .text, .wait]
        case .editing: return [.verticalText, .handwriting, .crosshair, .cell]
        case .moving: return [.grab, .grabbing, .move, .allScroll]
        case .dragging: return [.copy, .alias, .contextMenu, .ask]
        case .selection: return [.help, .person, .pin]
        case .processing: return [.progress, .notAllowed, .noDrop]
        case .zoom: return [.zoomIn, .zoomOut, .column, .row]
        case .axes: return [.horizontal, .vertical, .nwse, .nesw]
        case .edges: return [.west, .east, .north, .south]
        case .corners: return [.northWest, .southEast, .northEast, .southWest]
        }
    }
}

struct Bitmap: Codable, Equatable {
    static let maxDimension = 16384
    private static let format = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
    let width: Int
    let height: Int
    let pixels: Data

    init(width: Int, height: Int, draw: (CGContext) -> Void) throws {
        self.width = width
        self.height = height
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: Self.format), let buffer = context.data else {
            throw CursorError("无法读取指针像素")
        }
        draw(context)
        pixels = Data(bytes: buffer, count: context.bytesPerRow * height)
    }

    init(_ image: CGImage) throws {
        try self.init(width: image.width, height: image.height) { context in
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
    }

    static func transformFrames(_ pixels: inout Data, cellWidth: Int, cellHeight: Int, encoding: Bool) throws {
        let cellBytes = cellWidth * 4, rowBytes = cellBytes * Motion.columns
        guard pixels.count == cellBytes * cellHeight * Motion.frameCount else {
            throw CursorError("动画图集尺寸不符")
        }
        pixels.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) in
            let bytes = buffer.bindMemory(to: UInt8.self).baseAddress!
            for step in 1..<Motion.frameCount {
                let frame = encoding ? Motion.frameCount - step : step
                let offset = frame / Motion.columns * cellHeight * rowBytes + frame % Motion.columns * cellBytes
                let previous = (frame - 1) / Motion.columns * cellHeight * rowBytes + (frame - 1) % Motion.columns * cellBytes
                for row in 0..<cellHeight {
                    let target = bytes + (offset + row * rowBytes)
                    let source = bytes + (previous + row * rowBytes)
                    for byte in 0..<cellBytes {
                        target[byte] = encoding ? target[byte] &- source[byte] : target[byte] &+ source[byte]
                    }
                }
            }
        }
    }

    init(delta url: URL, cellWidth: Int, cellHeight: Int) throws {
        width = cellWidth * Motion.columns
        height = cellHeight * (Motion.frameCount / Motion.columns)
        let file = try Data(contentsOf: url, options: .mappedIfSafe)
        let digestSize = SHA256.Digest.byteCount
        let compressed = file.dropFirst(digestSize)
        guard !compressed.isEmpty, file.prefix(digestSize).elementsEqual(SHA256.hash(data: compressed)) else {
            throw CursorError("动画图集校验失败：\(url.lastPathComponent)")
        }
        let expected = width * height * 4
        var decoded = Data(count: expected + 1)
        let count = decoded.withUnsafeMutableBytes { destination in
            compressed.withUnsafeBytes { source in
                compression_decode_buffer(destination.bindMemory(to: UInt8.self).baseAddress!, destination.count,
                                          source.bindMemory(to: UInt8.self).baseAddress!, source.count, nil, COMPRESSION_LZMA)
            }
        }
        guard count == expected else { throw CursorError("动画图集解压失败：\(url.lastPathComponent)") }
        decoded.removeLast()
        try Self.transformFrames(&decoded, cellWidth: cellWidth, cellHeight: cellHeight, encoding: false)
        pixels = decoded
    }

    init(stacking frames: [Bitmap]) {
        width = frames[0].width
        height = frames[0].height * frames.count
        var strip = Data(capacity: width * height * 4)
        for frame in frames { strip.append(frame.pixels) }
        pixels = strip
    }

    func image(interpolate: Bool = false) throws -> CGImage {
        guard (1...Self.maxDimension).contains(width), (1...Self.maxDimension).contains(height), pixels.count == width * height * 4,
              let provider = CGDataProvider(data: pixels as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: Self.format), provider: provider,
                                  decode: nil, shouldInterpolate: interpolate, intent: .defaultIntent) else {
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

struct Motion: Sendable {
    struct Manifest: Decodable {
        struct State: Decodable {
            let atlas: String
            let portraitAtlas: String?
            let variantOf: String?
            let hotspots: [String: [Int]]
        }
        let fps, frames, columns: Int
        let loop: Bool
        let cell, sizes, offsets: [Int]
        let portraitCell: [Int]?
        let states: [String: State]
    }

    static let columns = 12, frameCount = 120
    private static let fps = 20
    static let interval = 1.0 / Double(fps)
    let samples: [Int]
    let sampleInterval: Double
    let frames: [Cursor]

    static func render(root: URL, manifest: Manifest, name: String, hotspots: [String: [Int]], base: Cursor,
                       layout: PortraitLayout?) throws -> [Cursor] {
        guard manifest.loop, manifest.fps == fps, manifest.frames == frameCount, manifest.columns == columns,
              manifest.cell == [240, 96], manifest.sizes == [32, 48, 64, 96], manifest.offsets == [0, 32, 80, 144],
              let state = manifest.states[name], state.hotspots == hotspots,
              name != "tsundere" || state.variantOf == "default" else {
            throw CursorError("\(name) 动画清单或点击坐标无效")
        }
        func atlas(_ path: String, width: Int, height: Int) throws -> CGImage {
            let url = root.appending(path: path)
            if url.pathExtension == "delta" {
                return try Bitmap(delta: url, cellWidth: width, cellHeight: height).image(interpolate: true)
            }
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil),
                  sheet.width == manifest.columns * width,
                  sheet.height == manifest.frames / manifest.columns * height else {
                throw CursorError("\(name) 动画图集无效")
            }
            return try Bitmap(sheet).image(interpolate: true)
        }
        let original = layout == nil || layout?.wheel == true
            ? try atlas(state.atlas, width: manifest.cell[0], height: manifest.cell[1]) : nil
        var portraits: CGImage?
        if layout != nil {
            guard manifest.portraitCell == [192, 144], let path = state.portraitAtlas else {
                throw CursorError("\(name) 人物动画配置无效")
            }
            portraits = try atlas(path, width: 192, height: 144)
        }
        return try (0..<manifest.frames).map { index in
            let column = index % manifest.columns, row = index / manifest.columns
            let portrait = portraits?.cropping(to: CGRect(x: column * 192, y: row * 144, width: 192, height: 144))
            let images = try [1, 2].map { density -> Bitmap in
                var tile: CGImage?
                if let original {
                    let side = (layout?.points ?? Int(base.size.width)) * density
                    guard let slot = manifest.sizes.firstIndex(of: side),
                          let crop = original.cropping(to: CGRect(x: column * manifest.cell[0] + manifest.offsets[slot],
                                                                 y: row * manifest.cell[1], width: side, height: side)) else {
                        throw CursorError("\(name) 第 \(index + 1) 帧裁切失败")
                    }
                    tile = crop
                }
                if let layout, let portrait {
                    return try layout.render(portrait, density: density, wheel: tile)
                }
                guard layout == nil, let tile else { throw CursorError("\(name) 人物帧缺失") }
                return try Bitmap(tile)
            }
            return Cursor(size: base.size, hotspot: base.hotspot, frames: 1, duration: 0, images: images)
        }
    }

    init(name: String, frames: [Cursor]) {
        self.frames = frames
        let range: Range<Int>
        switch name {
        case "default", "pointer": range = 0..<60
        case "text": range = 30..<90
        case "wait", "progress": range = 0..<40
        default: range = 0..<120
        }
        samples = (0..<24).map { range.lowerBound + ($0 * range.count + 12) / 24 }
        sampleInterval = Double(Float(range.count) / Float(Self.fps * samples.count))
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

    func index(at time: Double, compact: Bool) -> Int {
        if compact { return samples[Int(time / sampleInterval) % samples.count] }
        return Int(time / Self.interval) % frames.count
    }
}

struct Theme {
    static let percentages = [100, 125, 150, 175, 200]
    static let defaultPercent = 150
    let group: CursorGroup
    let points: Int
    let percent: Int

    struct Item: Identifiable {
        let asset: RenderedTheme.Asset
        var id: Role { asset.id }
        var label: String { asset.label }
        let preview: NSCursor
        let systemCursor: NSCursor?
        let previews: [NSCursor]

        init(_ asset: RenderedTheme.Asset) throws {
            self.asset = asset
            preview = try asset.cursor.preview()
            systemCursor = asset.id.systemCursor
            previews = (try? asset.motion?.frames.map { try $0.preview() }) ?? []
        }
    }

    private(set) var regular: [Item] = []
    private(set) var alternate: Item?

    init(group: CursorGroup, points: Int, percent: Int) {
        self.group = group
        self.points = points
        self.percent = percent
    }

    var settingsOnly: Theme { Theme(group: group, points: points, percent: percent) }

    func items(tsundere: Bool) -> [Item] {
        guard tsundere, let alternate else { return regular }
        return regular.map { $0.id == .default ? alternate : $0 }
    }

    init(_ rendered: RenderedTheme) throws {
        self.init(group: rendered.group, points: rendered.points, percent: rendered.percent)
        regular = try rendered.regular.map(Item.init)
        alternate = try rendered.alternate.map(Item.init)
    }
}

struct RenderedTheme: Sendable {
    struct Asset: Sendable {
        let id: Role
        let name: String
        let label: String
        let cursor: Cursor
        let motion: Motion?
    }

    let group: CursorGroup
    let points: Int
    let percent: Int
    let regular: [Asset]
    let alternate: Asset?

    private struct Manifest: Decodable {
        struct State: Decodable {
            struct Variant: Decodable {
                let file: String
                let hotspot: [Int]
            }
            let label: String
            let layers: [String]
            let png: [String: Variant]
        }
        let hotspotOrigin: String
        let states: [String: State]
    }

    init(points: Int, scale: Int, percent: Int = Theme.defaultPercent, group: CursorGroup = .common,
         animated: Bool = true, tsundere: Bool? = nil, excluding: Set<Role> = []) throws {
        self.group = group
        self.points = points
        self.percent = percent
        let root: URL
        if Bundle.main.bundleURL.pathExtension == "app" {
            guard let resources = Bundle.main.resourceURL else { throw CursorError("找不到应用内的指针素材") }
            root = resources
        } else {
            #if SORA_DISTRIBUTION
            throw CursorError("请保留完整的 SoraPointer.app，不能单独移动可执行文件")
            #else
            root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .appendingPathComponent("../../../art").standardizedFileURL
            #endif
        }
        let data = try Data(contentsOf: root.appending(path: "static/cursors.json"))
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard manifest.hotspotOrigin == "top-left", [32, 48].contains(points), [1, 2].contains(scale),
              Theme.percentages.contains(percent) else {
            throw CursorError("不支持的指针尺寸或坐标原点")
        }
        let motionRoot = root.appending(path: "motion")
        let motionManifest = animated ? try? JSONDecoder().decode(Motion.Manifest.self, from: Data(contentsOf: motionRoot.appending(path: "motion.json"))) : nil
        func load(_ role: Role, tsundere: Bool = false) throws -> Asset {
            guard let state = manifest.states[role.rawValue] else {
                throw CursorError("缺少状态 \(role.rawValue)")
            }
            let folder = root.appending(path: tsundere ? "tsundere" : "static")
            var hotspot = CGPoint.zero
            let images = try [1, 2].map { density -> CGImage in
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
                return image
            }
            let layout: PortraitLayout?
            let cursor: Cursor
            if percent == 100 {
                layout = nil
                cursor = Cursor(size: CGSize(width: points, height: points), hotspot: hotspot,
                                frames: 1, duration: 0, images: try images.map(Bitmap.init))
            } else {
                guard let portrait = state.layers.first(where: { $0.hasPrefix("layers/portraits/") }) else {
                    throw CursorError("缺少\(state.label)的分层配置")
                }
                let symbols = state.layers.filter { $0.hasPrefix("layers/symbols/") }
                    .map { root.appending(path: "static/\($0)") }
                let composition = try PortraitLayout(role: role, points: points, percent: percent,
                                                     originals: images, portrait: folder.appending(path: portrait), layers: symbols)
                layout = composition
                cursor = try composition.cursor(hotspot: hotspot)
            }
            let name = tsundere ? "tsundere" : role.rawValue
            let frames = motionManifest.flatMap {
                try? Motion.render(root: motionRoot, manifest: $0, name: name, hotspots: state.png.mapValues(\.hotspot),
                                   base: cursor, layout: layout)
            }
            return Asset(id: role, name: name, label: state.label, cursor: cursor,
                         motion: frames.map { Motion(name: name, frames: $0) })
        }
        regular = try group.roles.filter { !excluding.contains($0.setting) }.map {
            try load($0, tsundere: $0 == .default && tsundere == true)
        }
        alternate = group == .common && tsundere == nil ? try load(.default, tsundere: true) : nil
    }
}
