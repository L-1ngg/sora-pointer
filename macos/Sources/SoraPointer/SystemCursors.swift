import CoreGraphics
import Darwin
import Foundation

struct SystemCursors {
    private typealias Connect = @convention(c) () -> Int32
    private typealias Read = @convention(c) (
        Int32, UnsafePointer<CChar>, UnsafeMutablePointer<CGSize>, UnsafeMutablePointer<CGPoint>,
        UnsafeMutablePointer<Int>, UnsafeMutablePointer<Double>, UnsafeMutablePointer<Unmanaged<CFArray>?>
    ) -> Int32
    private typealias Write = @convention(c) (
        Int32, UnsafePointer<CChar>, Bool, Bool, Int, CFArray, CGSize, CGPoint, Double, UnsafeMutablePointer<Int32>
    ) -> Int32
    private typealias Remove = @convention(c) (Int32, UnsafePointer<CChar>, Bool) -> Int32

    private static let framework = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", RTLD_LAZY)
    private let connection: Int32
    private let read: Read
    private let write: Write
    private let remove: Remove

    init() throws {
        guard let handle = Self.framework,
              let connect = dlsym(handle, "CGSMainConnectionID"),
              let copyImages = dlsym(handle, "CGSCopyRegisteredCursorImages"),
              let register = dlsym(handle, "CGSRegisterCursorWithImages"),
              let unregister = dlsym(handle, "CGSRemoveRegisteredCursor") else {
            throw CursorError("此系统缺少全局指针接口，可在窗口内试用")
        }
        connection = unsafeBitCast(connect, to: Connect.self)()
        guard connection != 0 else { throw CursorError("请在已登录的 macOS 桌面运行") }
        read = unsafeBitCast(copyImages, to: Read.self)
        write = unsafeBitCast(register, to: Write.self)
        remove = unsafeBitCast(unregister, to: Remove.self)
    }

    func current(_ name: String) throws -> Cursor {
        var size = CGSize.zero
        var hotspot = CGPoint.zero
        var frames = 0
        var duration = 0.0
        var result: Unmanaged<CFArray>?
        let code = read(connection, name, &size, &hotspot, &frames, &duration, &result)
        guard code == 0, let array = result?.takeRetainedValue(), CFArrayGetCount(array) > 0,
              frames > 0, size.width > 0, size.height > 0 else {
            throw CursorError("无法备份 \(name)（\(code)）")
        }
        let images = try (array as NSArray).map { object -> Bitmap in
            guard CFGetTypeID(object as CFTypeRef) == CGImage.typeID else {
                throw CursorError("\(name) 的指针图片格式不支持")
            }
            return try Bitmap(object as! CGImage)
        }
        return Cursor(size: size, hotspot: hotspot, frames: frames, duration: duration, images: images)
    }

    private func register(_ cursor: Cursor, name: String, global: Bool) throws {
        let images = try cursor.images.map { try $0.image() }
        var seed: Int32 = 0
        let code = write(connection, name, global, false, cursor.frames, images as CFArray,
                         cursor.size, cursor.hotspot, cursor.duration, &seed)
        guard code == 0 else { throw CursorError("注册 \(cursor.frames) 帧指针失败（\(code)）") }
    }

    private func roundTrip(_ cursor: Cursor) throws {
        let temporary = "local.SoraPointer.\(UUID().uuidString)"
        try register(cursor, name: temporary, global: false)
        defer { _ = remove(connection, temporary, false) }
        guard try current(temporary) == cursor else { throw CursorError("临时指针回读不一致") }
    }

    struct Change: Codable {
        let name: String
        let original: Cursor
        let replacement: Cursor
    }

    func prepare(_ items: [Theme.Item], animated: Bool) throws -> [Change] {
        var changes: [Change] = []
        for item in items where !item.id.names.isEmpty {
            do {
                let originals = try item.id.names.map { name in
                    let original = try current(name)
                    try roundTrip(original)
                    return original
                }
                var replacement = item.cursor
                if animated, let motion = item.motion {
                    for compact in [false, true] {
                        let count = compact ? motion.samples.count : motion.previews.count
                        if item.cursor.images.contains(where: { $0.height * count > Bitmap.maxDimension }) { continue }
                        let candidate = motion.strip(compact: compact)
                        do {
                            try roundTrip(candidate)
                            replacement = candidate
                            break
                        } catch {
                            print("\(item.label) \(candidate.frames) 帧预检失败，\(error.localizedDescription)")
                        }
                    }
                }
                if replacement.frames == 1 { try roundTrip(replacement) }
                for (name, original) in zip(item.id.names, originals) {
                    changes.append(Change(name: name, original: original, replacement: replacement))
                }
            } catch {
                print("\(item.label)仅窗口内可用，\(error.localizedDescription)")
            }
        }
        guard !changes.isEmpty else { throw CursorError("没有能够原样恢复的系统指针") }
        return changes
    }

    func replace(_ name: String, with cursor: Cursor) throws {
        try register(cursor, name: name, global: true)
        guard try current(name) == cursor else { throw CursorError("\(name) 写入后回读不一致") }
    }
}

final class Trial {
    private static let folder = URL.applicationSupportDirectory.appending(path: "SoraPointer")
    private static let backup = folder.appending(path: "Trial.plist")
    static var pending: Bool { FileManager.default.fileExists(atPath: backup.path) }

    private let lock: Int32
    private let system: SystemCursors
    private var recorded: [SystemCursors.Change] = []

    init() throws {
        system = try SystemCursors()
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        let descriptor = open(Self.folder.path, O_RDONLY | O_DIRECTORY | O_EXLOCK | O_NONBLOCK)
        guard descriptor >= 0 else { throw CursorError("无法锁定备份目录，请确认没有其他试用进程") }
        lock = descriptor
    }

    deinit { close(lock) }

    func begin(_ items: [Theme.Item], animated: Bool) throws -> [Role: Int] {
        guard !Self.pending else { throw CursorError("请先恢复上一次试用") }
        let changes = try system.prepare(items, animated: animated)
        do {
            for change in changes {
                let current = try system.current(change.name)
                if current == change.replacement { continue }
                guard current == change.original else {
                    throw CursorError("试用前 \(change.name) 已被其他程序更改")
                }
                let pending = recorded + [change]
                try PropertyListEncoder().encode(pending).write(to: Self.backup, options: .atomic)
                recorded = pending
                try system.replace(change.name, with: change.replacement)
            }
        } catch {
            if !recorded.isEmpty { try restore() }
            throw error
        }
        var active: [Role: Int] = [:]
        for item in items {
            active[item.id] = changes.first { item.id.names.contains($0.name) }?.replacement.frames
        }
        return active
    }

    @discardableResult
    func restore() throws -> String {
        if recorded.isEmpty {
            guard Self.pending else { return "没有待恢复的试用指针。" }
            let data = try Data(contentsOf: Self.backup)
            recorded = try PropertyListDecoder().decode([SystemCursors.Change].self, from: data)
        }
        var remaining: [SystemCursors.Change] = []
        var conflicts: [SystemCursors.Change] = []
        var failures: [String] = []
        for change in recorded.reversed() {
            do {
                guard Role.allCases.contains(where: { $0.names.contains(change.name) }) else {
                    throw CursorError("备份包含未知指针")
                }
                let current = try system.current(change.name)
                if current == change.original { continue }
                guard current == change.replacement else {
                    conflicts.append(change)
                    continue
                }
                try system.replace(change.name, with: change.original)
            } catch {
                remaining.append(change)
                failures.append(error.localizedDescription)
            }
        }
        if !conflicts.isEmpty {
            let archive = Self.folder.appending(path: "Conflict-\(UUID().uuidString).plist")
            try PropertyListEncoder().encode(conflicts).write(to: archive, options: .atomic)
        }
        if !remaining.isEmpty {
            recorded = remaining.reversed()
            try PropertyListEncoder().encode(recorded).write(to: Self.backup, options: .atomic)
            throw CursorError(failures.joined(separator: "\n"))
        }
        if Self.pending { try FileManager.default.removeItem(at: Self.backup) }
        recorded = []
        return conflicts.isEmpty ? "已恢复试用前的指针并核对图片和点击位置。" :
            "已恢复试用指针。保留了其他程序更改的 \(conflicts.count) 项，原始备份已另存。"
    }
}
