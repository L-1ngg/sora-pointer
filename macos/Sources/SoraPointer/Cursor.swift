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

struct Theme {
    struct Item: Identifiable {
        let id: Role
        let label: String
        let cursor: Cursor
        let preview: NSCursor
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

    let items: [Item]

    init(points: Int, scale: Int) throws {
        let root: URL
        if Bundle.main.bundleURL.pathExtension == "app", let resources = Bundle.main.resourceURL {
            root = resources.appending(path: "static")
        } else {
            root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .appendingPathComponent("../../../art/static").standardizedFileURL
        }
        let data = try Data(contentsOf: root.appendingPathComponent("cursors.json"))
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard manifest.hotspotOrigin == "top-left", [32, 48].contains(points), [1, 2].contains(scale) else {
            throw CursorError("不支持的指针尺寸或坐标原点")
        }
        items = try Role.allCases.map { role in
            guard let state = manifest.states[role.rawValue] else {
                throw CursorError("缺少状态 \(role.rawValue)")
            }
            var hotspot = CGPoint.zero
            let images = try [1, 2].map { density -> Bitmap in
                let side = points * density
                guard let variant = state.png[String(side)], variant.hotspot.count == 2,
                      variant.hotspot.allSatisfy({ (0..<side).contains($0) }),
                      let source = CGImageSourceCreateWithURL(root.appendingPathComponent(variant.file) as CFURL, nil),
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
            return try Item(id: role, label: state.label, cursor: cursor, preview: cursor.preview())
        }
    }
}
