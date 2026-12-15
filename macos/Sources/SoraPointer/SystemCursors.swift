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

    struct Change: Codable, Equatable {
        let name: String
        let original: Cursor
        let replacement: Cursor
    }

    struct Plan {
        var changes: [Change] = []
        var frames: [Role: Int] = [:]
        var unavailable: [Role: String] = [:]

        mutating func append(_ group: Plan) {
            changes.append(contentsOf: group.changes)
            frames.merge(group.frames) { _, next in next }
            unavailable.merge(group.unavailable) { _, next in next }
        }
    }

    func original(for role: Role) throws -> Cursor {
        let names = role.names
        guard !names.isEmpty else { throw CursorError("没有确认独立的 macOS 系统指针") }
        _ = role.systemCursor?.image
        let originals = try names.map(current)
        guard let original = originals.first, originals.allSatisfy({ $0 == original }) else {
            throw CursorError("同一状态的系统指针不同，无法保证同步恢复")
        }
        do {
            try roundTrip(original)
        } catch {
            throw CursorError("无法原样恢复 \(original.frames) 帧的系统指针。\(error.localizedDescription)")
        }
        return original
    }

    func prepare(_ items: [RenderedTheme.Asset], animated: Bool) -> Plan {
        var plan = Plan()
        for item in items {
            if item.id == .noDrop && items.contains(where: { $0.id == .notAllowed }) { continue }
            do {
                let original = try original(for: item.id)
                var replacement = item.cursor
                if animated, let motion = item.motion {
                    for compact in [false, true] {
                        let count = compact ? motion.samples.count : motion.frames.count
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
                for name in item.id.names {
                    plan.changes.append(Change(name: name, original: original, replacement: replacement))
                }
                plan.frames[item.id] = replacement.frames
            } catch {
                plan.unavailable[item.id] = error.localizedDescription
            }
        }
        if items.contains(where: { $0.id == .notAllowed }) && items.contains(where: { $0.id == .noDrop }) {
            plan.frames[.noDrop] = plan.frames[.notAllowed]
            plan.unavailable[.noDrop] = plan.unavailable[.notAllowed]
        }
        return plan
    }

    func replace(_ name: String, with cursor: Cursor) throws {
        try register(cursor, name: name, global: true)
        guard try current(name) == cursor else { throw CursorError("\(name) 写入后回读不一致") }
    }
}

final class Trial {
    enum Issue: Equatable {
        case reverted
        case conflict
        case failed(String)
    }

    struct Inspection {
        var issues: [Role: Issue] = [:]
        var backupValid = true

        var reapplicable: Set<Role> {
            backupValid ? Set(issues.filter { $0.value == .reverted }.keys) : []
        }
    }

    private static let folder = URL.applicationSupportDirectory.appending(path: "SoraPointer")
    private static let backup = folder.appending(path: "Trial.plist")
    static var pending: Bool { FileManager.default.fileExists(atPath: backup.path) }

    private let lock: Int32
    let system: SystemCursors
    private var recorded: [SystemCursors.Change] = []
    private var applied: [String: SystemCursors.Change] = [:]
    var needsRestore: Bool { !recorded.isEmpty }

    init() throws {
        system = try SystemCursors()
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        let descriptor = open(Self.folder.path, O_RDONLY | O_DIRECTORY | O_EXLOCK | O_NONBLOCK)
        guard descriptor >= 0 else { throw CursorError("无法锁定备份目录。若另一实例正在运行，请先在该实例停用主题或结束试用。") }
        lock = descriptor
    }

    deinit { close(lock) }

    func begin(_ plan: SystemCursors.Plan) throws {
        guard !Self.pending else { throw CursorError("请先恢复原指针") }
        guard !plan.changes.isEmpty else { throw CursorError("所选状态中没有可安全替换的系统指针") }
        guard Set(plan.changes.map(\.name)).count == plan.changes.count else {
            throw CursorError("多个状态重复指定了同一个系统指针")
        }
        do {
            for change in plan.changes {
                guard try system.current(change.name) == change.original else {
                    throw CursorError("替换前 \(change.name) 已被其他程序更改")
                }
            }
            let pending = plan.changes.filter { $0.original != $0.replacement }
            if !pending.isEmpty {
                try PropertyListEncoder().encode(pending).write(to: Self.backup, options: .atomic)
                recorded = pending
            }
            for change in recorded {
                let current = try system.current(change.name)
                if current == change.replacement { continue }
                guard current == change.original else {
                    throw CursorError("替换前 \(change.name) 已被其他程序更改")
                }
                try system.replace(change.name, with: change.replacement)
            }
            for change in plan.changes where try system.current(change.name) != change.replacement {
                throw CursorError("\(change.name) 未保持替换结果")
            }
            applied = Dictionary(uniqueKeysWithValues: plan.changes.map { ($0.name, $0) })
        } catch {
            if !recorded.isEmpty { try restore() }
            throw error
        }
    }

    func check(reapplying requested: Set<Role> = []) -> Inspection {
        var result = Inspection()
        if !recorded.isEmpty {
            let saved = try? PropertyListDecoder().decode([SystemCursors.Change].self,
                                                         from: Data(contentsOf: Self.backup, options: .mappedIfSafe))
            result.backupValid = saved == recorded
        }
        for role in Role.allCases where role == role.setting {
            let entries = role.names.compactMap { applied[$0] }
            guard !entries.isEmpty else { continue }
            do {
                _ = role.systemCursor?.image
                var attempted = Set<String>()
                while true {
                    var reverted: SystemCursors.Change?
                    for entry in entries {
                        let current = try system.current(entry.name)
                        if current == entry.replacement { continue }
                        guard current == entry.original else {
                            result.issues[role] = .conflict
                            break
                        }
                        if reverted == nil { reverted = entry }
                    }
                    guard result.issues[role] == nil, let reverted else { break }
                    guard result.backupValid, requested.contains(role) else {
                        result.issues[role] = .reverted
                        break
                    }
                    guard attempted.insert(reverted.name).inserted else {
                        throw CursorError("\(reverted.name) 未保持替换结果")
                    }
                    try system.replace(reverted.name, with: reverted.replacement)
                }
            } catch {
                result.issues[role] = .failed(error.localizedDescription)
            }
        }
        result.issues[.noDrop] = result.issues[.notAllowed]
        return result
    }

    @discardableResult
    func restore() throws -> String {
        applied = [:]
        if recorded.isEmpty {
            guard Self.pending else { return "没有待恢复的指针。" }
            let data = try Data(contentsOf: Self.backup)
            recorded = try PropertyListDecoder().decode([SystemCursors.Change].self, from: data)
        }
        var remaining: [SystemCursors.Change] = []
        var conflicts: [SystemCursors.Change] = []
        var failures: [String] = []
        var handled: Set<Role> = []
        for change in recorded.reversed() {
            guard let role = Role.allCases.first(where: { $0.names.contains(change.name) }) else {
                remaining.append(change)
                failures.append("备份包含未知指针")
                continue
            }
            guard handled.insert(role).inserted else { continue }
            _ = role.systemCursor?.image
            let related = role.names.compactMap { name in recorded.first { $0.name == name } }
            do {
                let changed = try role.names.contains { name in
                    let entry = related.first { $0.name == name } ?? change
                    let current = try system.current(name)
                    return current != entry.original && current != entry.replacement
                }
                if changed {
                    conflicts.append(contentsOf: related)
                    continue
                }
                for entry in related {
                    let current = try system.current(entry.name)
                    if current == entry.original { continue }
                    guard current == entry.replacement else {
                        throw CursorError("恢复时 \(entry.name) 已被其他程序更改")
                    }
                    try system.replace(entry.name, with: entry.original)
                }
                for entry in related where try system.current(entry.name) != entry.original {
                    throw CursorError("\(entry.name) 恢复后回读不一致")
                }
            } catch {
                remaining.append(contentsOf: related.reversed())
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
        return conflicts.isEmpty ? "已恢复原指针并核对图片和点击位置。" :
            "其余指针已恢复。\(conflicts.count) 个标识因外部改动保留现状，备份另存于 \(Self.folder.path)。"
    }
}
