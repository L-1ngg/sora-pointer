import CoreGraphics
import Foundation
import ImageIO

struct PortraitLayout {
    let points: Int
    let wheel: Bool
    private let role: Role
    private let growth: Int
    private let side: Int
    private let top: Int
    private let portrait: CGImage
    private let symbols: [CGImage]
    private let handles: [(tip: CGImage, original: CGImage)]

    init(role: Role, points: Int, percent: Int, originals: [CGImage], portrait: URL, layers: [URL]) throws {
        guard let symbol = layers.first else { throw CursorError("缺少指针符号") }
        self.points = points
        self.role = role
        let body = try Self.layer(portrait)
        self.portrait = body
        wheel = role == .wait || role == .progress
        let effective = role == .text || role == .verticalText ? min(125, percent) : percent
        let growth = points * (effective - 100) / 100
        self.growth = growth
        let zoom = role == .zoomIn || role == .zoomOut
        top = zoom ? growth / 2 : (growth * 3 + 7) / 8
        if zoom {
            guard layers.count == 2 else { throw CursorError("缺少放大镜柄尾") }
            let handle = try Self.layer(layers[1])
            handles = try originals.map { original in
                let size = original.width
                let enlarged = Self.placement(role: role, points: points, growth: growth, density: size / points, baseline: size)
                let tip = try Bitmap(width: size, height: size) { context in
                    context.interpolationQuality = .high
                    context.draw(handle, in: CGRect(x: 0, y: size / 4, width: size, height: size * 3 / 4))
                    context.setBlendMode(.destinationIn)
                    context.draw(handle, in: enlarged)
                }.image()
                return (tip, original)
            }
        } else {
            handles = []
        }
        switch role {
        case .default, .pointer, .zoomIn, .zoomOut:
            side = points + (growth * 2 + 2) / 3
            let layer = try Self.layer(symbol)
            symbols = try originals.map { original in
                let size = original.width
                return try Bitmap(width: size, height: size) { context in
                    context.interpolationQuality = .high
                    context.draw(layer, in: CGRect(x: 0, y: size / 4, width: size, height: size * 3 / 4))
                    if zoom { return }
                    context.clip(to: [
                        CGRect(x: 0, y: 0, width: size / 4, height: size),
                        CGRect(x: 0, y: size * 9 / 16, width: size * 5 / 16, height: size),
                        CGRect(x: 0, y: size * 4 / 5, width: size * 3 / 8, height: size)
                    ])
                    context.setBlendMode(.copy)
                    context.draw(original, in: CGRect(x: 0, y: 0, width: size, height: size))
                }.image()
            }
        case .text, .verticalText:
            side = points + growth
            symbols = try originals.map { image in
                let verticalWidths = [32: 16, 48: 22, 64: 31, 96: 42]
                let width = role == .text ? image.width * 5 / 16 : verticalWidths[image.width]
                guard let width, let crop = image.cropping(to: CGRect(x: 0, y: 0, width: width, height: image.height)) else {
                    throw CursorError("无法读取文本符号")
                }
                return crop
            }
        case .wait, .progress:
            side = points + growth * 3 / 4
            symbols = try originals.map(Self.windmill)
        default:
            side = points + growth * 3 / 4
            let icon = try Self.layer(symbol)
            symbols = try originals.map { try Self.isolate($0, symbol: icon, portrait: body) }
        }
    }

    private static func layer(_ url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width == 1200, image.height == 900 else {
            throw CursorError("分层素材无效：\(url.lastPathComponent)")
        }
        return image
    }

    private static func windmill(_ image: CGImage) throws -> CGImage {
        let rect = CGRect(x: 0, y: 0, width: image.width * 5 / 16, height: image.height * 7 / 16)
        guard let symbol = image.cropping(to: rect) else { throw CursorError("无法读取指针符号") }
        return symbol
    }

    private static func isolate(_ original: CGImage, symbol: CGImage, portrait: CGImage) throws -> CGImage {
        let size = original.width
        let bounds = CGRect(x: 0, y: size / 4, width: size, height: size * 3 / 4)
        func mask(_ layer: CGImage) throws -> Data {
            try Bitmap(width: size, height: size) { context in
                context.interpolationQuality = .high
                context.draw(layer, in: bounds)
            }.pixels
        }
        let icon = try mask(symbol), body = try mask(portrait)
        let rows = (0..<size * 3 / 4).map { row -> CGRect in
            let offset = row * size * 4 + 3
            let columns = 0..<size / 2
            let left = columns.first { body[offset + 4 * $0] > 4 } ?? columns.endIndex
            let right = columns.last { icon[offset + 4 * $0] > 4 }.map { $0 + 1 } ?? 0
            let width = min(left, (max(size / 4, right) + left + 1) / 2)
            return CGRect(x: 0, y: size - row - 1, width: width, height: 1)
        }
        return try Bitmap(width: size, height: size) { context in
            context.clip(to: rows)
            context.draw(original, in: CGRect(x: 0, y: 0, width: size, height: size))
        }.image()
    }

    private static func placement(role: Role, points: Int, growth: Int, density: Int, baseline: Int) -> CGRect {
        if role == .verticalText, points == 32 {
            let original = density == 1 ? CGRect(x: 18, y: 5, width: 13, height: 13)
                                        : CGRect(x: 35, y: 10, width: 27, height: 27)
            let scale = original.width * CGFloat(points + growth) / CGFloat(points * 400)
            return CGRect(x: original.minX + CGFloat(density) - 541 * scale,
                          y: CGFloat(baseline) - original.midY - (900 - 432) * scale,
                          width: 1200 * scale, height: 900 * scale)
        }
        let anchor: CGPoint
        switch role {
        case .default, .pointer: anchor = CGPoint(x: 450, y: 425)
        case .zoomIn, .zoomOut: anchor = CGPoint(x: 458, y: 588)
        case .text, .verticalText: anchor = CGPoint(x: 150, y: 425)
        default: anchor = CGPoint(x: 300, y: 425)
        }
        let width = (points + growth) * density
        let shift = CGFloat(growth * density) / 1200
        let left = Int((anchor.x * shift).rounded())
        let up = Int((anchor.y * shift).rounded())
        return CGRect(x: -left, y: baseline + up - width * 3 / 4, width: width, height: width * 3 / 4)
    }

    func cursor(hotspot: CGPoint) throws -> Cursor {
        let images = try [1, 2].map { try render(portrait, density: $0) }
        return Cursor(size: CGSize(width: side, height: side),
                      hotspot: CGPoint(x: hotspot.x, y: hotspot.y + CGFloat(top)),
                      frames: 1, duration: 0, images: images)
    }

    func render(_ portrait: CGImage, density: Int, wheel: CGImage? = nil) throws -> Bitmap {
        let symbol = try wheel.map(Self.windmill) ?? symbols[density - 1]
        let extent = side * density
        let baseline = extent - top * density
        let area = CGRect(x: 0, y: baseline - symbol.height, width: symbol.width, height: symbol.height)
        let body = Self.placement(role: role, points: points, growth: growth, density: density, baseline: baseline)
        return try Bitmap(width: extent, height: extent) { context in
            let behind = role == .default || role == .pointer || !handles.isEmpty
            if behind { context.draw(symbol, in: area) }
            context.interpolationQuality = .high
            context.draw(portrait, in: body)
            if !behind { context.draw(symbol, in: area) }
            if !handles.isEmpty {
                let handle = handles[density - 1]
                context.draw(handle.tip, in: area)
                let scale = CGFloat(symbol.width) / 1200
                let radius = 202 * scale
                let center = CGPoint(x: 220 * scale, y: CGFloat(baseline) - 295 * scale)
                context.setShouldAntialias(false)
                context.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius,
                                              width: radius * 2, height: radius * 2))
                context.clip()
                context.setBlendMode(.copy)
                context.draw(handle.original, in: area)
            }
        }
    }
}
