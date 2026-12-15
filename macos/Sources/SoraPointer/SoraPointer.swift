import Combine
import ServiceManagement
import SwiftUI

private final class Target: NSView {
    var cursor = NSCursor.arrow
    var report: (CGPoint) -> Void = { _ in }
    private var hovering = false
    override var isFlipped: Bool { true }

    override func cursorUpdate(with event: NSEvent) {
        cursor.set()
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }

    func display(_ next: NSCursor) {
        guard next !== cursor else { return }
        cursor = next
        if hovering, let window, window.isKeyWindow,
           bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) {
            cursor.set()
        }
    }

    override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        report(CGPoint(x: location.x - bounds.midX, y: location.y - bounds.midY))
    }
}

private struct HitArea: NSViewRepresentable {
    let cursor: NSCursor
    let report: (CGPoint) -> Void

    func makeNSView(context: Context) -> Target {
        let view = Target()
        view.addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .inVisibleRect,
                                                                  .cursorUpdate, .mouseEnteredAndExited],
                                            owner: view, userInfo: nil))
        return view
    }

    func updateNSView(_ view: Target, context: Context) {
        view.report = report
        view.display(cursor)
    }
}

private extension Trial.Issue {
    var label: String {
        switch self {
        case .reverted: return "已还原"
        case .conflict: return "外部改动，已保留"
        case .failed: return "检查或写入失败"
        }
    }

    var detail: String {
        if case .failed(let reason) = self { return reason }
        return label
    }
}

private struct TargetCard: View {
    let item: Theme.Item
    @Binding var included: Bool
    let editable: Bool
    let animated: Bool
    let globalFrames: Int?
    let issue: Trial.Issue?
    let unavailable: String?
    let time: Double
    let offset: CGPoint?
    let report: (CGPoint) -> Void

    private var preview: NSCursor {
        guard animated, globalFrames != 1, let motion = item.asset.motion, !item.previews.isEmpty else { return item.preview }
        return item.previews[motion.index(at: time, compact: globalFrames == motion.samples.count)]
    }

    private var cursor: NSCursor {
        if globalFrames != nil, let system = item.systemCursor { return system }
        return preview
    }

    private var mode: String {
        let scope = globalFrames == nil ? "窗口" : "全局"
        let frames = globalFrames ?? max(1, item.previews.count)
        if !animated { return "\(scope) · 静态" }
        return frames == 1 ? "\(scope) · 回退静态" : "\(scope) · \(frames) 帧"
    }

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: preview.image).frame(height: 90)
            if unavailable != nil || item.id == .noDrop {
                Text(item.label).font(.headline)
            } else {
                Toggle(item.label, isOn: $included)
                    .toggleStyle(.checkbox).font(.headline).disabled(!editable)
            }
            VStack(spacing: 3) {
                Text(mode).foregroundStyle(.secondary)
                if let issue {
                    Text(issue.label).foregroundStyle(.orange).help(issue.detail)
                } else if let unavailable {
                    Text("仅窗口预览").foregroundStyle(.secondary).help(unavailable)
                } else if item.id == .noDrop {
                    Text("跟随「禁止操作」").foregroundStyle(.secondary)
                } else if globalFrames != nil {
                    Text("已启用").foregroundStyle(.indigo)
                } else {
                    Text(included ? "已选入主题" : "保留原指针").foregroundStyle(.secondary)
                }
            }
            ZStack {
                Circle().stroke(.indigo.opacity(0.2)).frame(width: 48)
                Circle().stroke(.indigo.opacity(0.6)).frame(width: 24)
                Circle().fill(.indigo).frame(width: 4)
                if let offset {
                    Circle().fill(.orange).frame(width: 4).offset(x: offset.x, y: offset.y)
                }
            }
            .frame(maxWidth: .infinity).frame(height: 68)
            .overlay(HitArea(cursor: cursor, report: report))
            if let offset {
                Text(String(format: "%+.1f, %+.1f pt", offset.x, offset.y)).monospacedDigit()
            } else {
                Text("点击圆心").foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .padding(.vertical, 16)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
    }
}

private final class Session: ObservableObject {
    static var primaryScale: Int? {
        NSScreen.screens.first.map { $0.backingScaleFactor == 2 ? 2 : 1 }
    }

    private static var idleStatus: String {
        Trial.pending ? "检测到指针备份。若没有其他实例正在使用主题，请先恢复原指针。" :
            "勾选要替换的状态。将指针移入圆环，点击可查看落点偏差。"
    }

    @Published private(set) var theme: Theme
    @Published private(set) var loading = false
    @Published private(set) var preparing: (current: Int, total: Int)?
    @Published var animated: Bool {
        didSet { defaults?.set(animated, forKey: "animated") }
    }
    @Published var tsundere: Bool {
        didSet { defaults?.set(tsundere, forKey: "tsundere") }
    }
    @Published private(set) var excluded: Set<Role> {
        didSet { defaults?.set(excluded.map(\.rawValue).sorted(), forKey: "excludedRoles") }
    }
    @Published var visible = false {
        didSet { if !visible { previous = nil } }
    }
    @Published var login = SMAppService.Status.notRegistered
    var showSettings: () -> Void = {}
    @Published var offsets: [Role: CGPoint] = [:]
    @Published var active: [Role: Int] = [:]
    @Published private(set) var inspection = Trial.Inspection()
    @Published private(set) var unavailable: [Role: String] = [:]
    @Published var seconds = 0
    @Published var status = Session.idleStatus
    @Published private var screenScale: Int
    private var scale: Int
    private let defaults: UserDefaults?
    private var previewOpen = false
    private var previous: Theme?
    private var trial: Trial?
    private var timer: Timer?
    private var signals: [DispatchSourceSignal] = []
    var commandLine: Bool { defaults == nil }
    var hasTrial: Bool { trial != nil }
    var enabled: Bool { hasTrial && seconds == 0 && !active.isEmpty }
    var scaleNotice: String? {
        hasTrial && scale != screenScale ? "主屏已变为 \(screenScale)×，停用后更新点击位置。" : nil
    }
    var issues: [Role: Trial.Issue] { inspection.issues }
    var checkSummary: String {
        if issues.isEmpty && inspection.backupValid { return "已核对 \(active.count) 项，均与启用时一致。" }
        let restored = issues.values.filter { $0 == .reverted }.count
        let conflicts = issues.values.filter { $0 == .conflict }.count
        let failed = issues.count - restored - conflicts
        return [inspection.backupValid ? nil : "原指针备份缺失或已改变，请停用并恢复原指针",
                restored == 0 ? nil : "\(restored) 项已还原",
                conflicts == 0 ? nil : "\(conflicts) 项有外部改动，已保留",
                failed == 0 ? nil : "\(failed) 项未能确认，请重新检查"]
            .compactMap { $0 }.joined(separator: "。")
    }
    var canEdit: Bool { !loading && !hasTrial && !Trial.pending }
    var selected: Set<Role> {
        Set(Role.allCases.filter { unavailable[$0] == nil && !excluded.contains($0.setting) })
    }

    init(scale: Int, group: CursorGroup, defaults: UserDefaults?) throws {
        self.scale = scale
        screenScale = scale
        self.defaults = defaults
        animated = defaults?.object(forKey: "animated") as? Bool ?? true
        tsundere = defaults?.bool(forKey: "tsundere") ?? false
        excluded = Set((defaults?.stringArray(forKey: "excludedRoles") ?? []).compactMap(Role.init(rawValue:)).map(\.setting))
        let points = defaults?.integer(forKey: "points") == 32 ? 32 : 48
        let percent = defaults?.integer(forKey: "percent") ?? 0
        let savedGroup = defaults?.string(forKey: "group").flatMap(CursorGroup.init(rawValue:))
        theme = Theme(group: savedGroup ?? group, points: points,
                      percent: Theme.percentages.contains(percent) ? percent : Theme.defaultPercent)
        if commandLine { try preparePreview() } else { checkAvailability() }
    }

    func preparePreview() throws {
        if theme.regular.isEmpty {
            theme = try Theme(RenderedTheme(points: theme.points, scale: scale, percent: theme.percent, group: theme.group))
        }
        previewOpen = true
    }

    func closePreview() {
        previewOpen = false
        visible = false
        if seconds == 0 { theme = theme.settingsOnly }
    }

    func include(_ role: Role, _ included: Bool) {
        guard canEdit else { return }
        if included { excluded.remove(role.setting) } else { excluded.insert(role.setting) }
    }

    func selectAll(_ included: Bool) {
        guard canEdit else { return }
        excluded = included ? [] : Set(Role.allCases.filter { !$0.names.isEmpty }.map(\.setting))
    }

    func setLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            status = "无法更改登录项。\(error.localizedDescription)"
        }
        login = SMAppService.mainApp.status
    }

    private func checkAvailability(_ roles: [Role] = Role.allCases) {
        var blocked = unavailable
        do {
            let system = try SystemCursors()
            for role in roles where role == role.setting {
                do {
                    _ = try system.original(for: role)
                    blocked[role] = nil
                } catch {
                    blocked[role] = error.localizedDescription
                }
            }
            blocked[.noDrop] = blocked[.notAllowed]
        } catch {
            blocked = Dictionary(uniqueKeysWithValues: Role.allCases.map { ($0, error.localizedDescription) })
        }
        unavailable = blocked
    }

    func desktopChanged() {
        if let current = Self.primaryScale { screenScale = current }
        if enabled { check() }
        refreshScale()
    }

    private func refreshScale() {
        guard !loading, !hasTrial, scale != screenScale else { return }
        if previewOpen {
            select()
        } else {
            scale = screenScale
            previous = nil
            offsets.removeAll()
        }
    }

    func select(points: Int? = nil, percent: Int? = nil, group: CursorGroup? = nil) {
        let points = points ?? theme.points
        let percent = percent ?? theme.percent
        let group = group ?? theme.group
        let scale = hasTrial ? self.scale : screenScale
        let settingsChanged = points != theme.points || percent != theme.percent || group != theme.group
        guard !loading, !hasTrial || (enabled && points == theme.points && percent == theme.percent),
              settingsChanged || scale != self.scale else { return }
        if !hasTrial && settingsChanged { status = Session.idleStatus }
        if scale == self.scale, let previous, previous.points == points, previous.percent == percent, previous.group == group {
            display(previous, scale: scale)
            return
        }
        loading = true
        Task { @MainActor [scale, enabled] in
            defer {
                loading = false
                if scale != screenScale { refreshScale() }
            }
            do {
                let rendered = try await Task.detached(priority: .userInitiated) {
                    try RenderedTheme(points: points, scale: scale, percent: percent, group: group)
                }.value
                display(try Theme(rendered), scale: scale)
            } catch {
                if self.enabled == enabled { status = "保留上次设置。\(error.localizedDescription)" }
            }
        }
    }

    private func display(_ next: Theme, scale: Int) {
        previous = visible && self.scale == scale ? theme : nil
        self.scale = scale
        theme = previewOpen ? next : next.settingsOnly
        defaults?.set(next.points, forKey: "points")
        defaults?.set(next.percent, forKey: "percent")
        defaults?.set(next.group.rawValue, forKey: "group")
        offsets.removeAll()
        if !hasTrial { checkAvailability(next.group.roles) }
    }

    func observeExits() {
        signal(SIGPIPE, SIG_IGN)
        for number in [SIGINT, SIGTERM, SIGHUP] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { [weak self] in
                guard let self else { return }
                if self.commandLine { self.finish() } else { NSApp.terminate(nil) }
            }
            source.resume()
            signals.append(source)
        }
    }

    private func apply(_ plan: SystemCursors.Plan, with trial: Trial) throws {
        guard let current = Self.primaryScale else { throw CursorError("未检测到主屏，请连接显示器后重试。") }
        if current != scale {
            screenScale = current
            refreshScale()
            throw CursorError("主屏倍率已改变，请在点击位置更新后重试。")
        }
        do {
            try trial.begin(plan)
        } catch {
            if trial.needsRestore { self.trial = trial }
            throw error
        }
        self.trial = trial
        active = plan.frames
        unavailable.merge(plan.unavailable) { _, reason in reason }
        offsets.removeAll()
    }

    func enable() {
        let selected = selected
        guard canEdit, !selected.isEmpty else { return }
        loading = true
        let points = theme.points, percent = theme.percent
        let groups = CursorGroup.allCases.filter { !selected.isDisjoint(with: $0.roles) }
        let skipped = Set(Role.allCases).subtracting(selected)
        Task { @MainActor [scale, animated, tsundere] in
            defer {
                preparing = nil
                loading = false
                refreshScale()
            }
            do {
                let owner = try Trial()
                var plan = SystemCursors.Plan()
                for (index, group) in groups.enumerated() {
                    preparing = (index + 1, groups.count)
                    let rendered = try await Task.detached(priority: .userInitiated) {
                        try autoreleasepool {
                            try RenderedTheme(points: points, scale: scale, percent: percent, group: group,
                                              animated: animated, tsundere: tsundere, excluding: skipped)
                        }
                    }.value
                    autoreleasepool {
                        plan.append(owner.system.prepare(rendered.regular, animated: animated))
                    }
                }
                try apply(plan, with: owner)
                let motionCount = active.values.filter { $0 > 1 }.count
                status = "已启用 \(active.count) 种指针，其中 \(motionCount) 种动态。关闭窗口后可在菜单栏停用主题。"
            } catch {
                status = "主题未启用。\(error.localizedDescription)"
                if !visible { showSettings() }
            }
        }
    }

    func check(reapplying requested: Set<Role> = []) {
        guard enabled, let trial else { return }
        let stale = !requested.isEmpty && requested != inspection.reapplicable
        inspection = trial.check(reapplying: stale ? [] : requested)
        status = stale ? "已还原的指针有变化，本次未写入。请重新核对。\(checkSummary)" : checkSummary
        if !requested.isEmpty && !visible && (stale || !inspection.backupValid) { showSettings() }
    }

    func start(duration: Int) throws {
        guard !loading, !hasTrial else { throw CursorError("请等待当前操作完成") }
        let trial = try Trial()
        let items = theme.items(tsundere: tsundere).filter { !excluded.contains($0.id.setting) }
        let plan = trial.system.prepare(items.filter { unavailable[$0.id] == nil }.map(\.asset), animated: animated)
        try apply(plan, with: trial)
        seconds = duration
        let local = items.filter { active[$0.id] == nil }.map(\.label)
        let counts = items.compactMap { item in active[item.id].map { "\(item.label) \($0) 帧" } }
        status = "正在试用「\(theme.group.rawValue)」，\(counts.joined(separator: "、"))。"
        if !local.isEmpty { status += "\(local.joined(separator: "、"))仅在窗口预览。" }
        let deadline = ContinuousClock.now.advanced(by: .seconds(duration))
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self else { return }
            let remaining = ContinuousClock.now.duration(to: deadline).components
            self.seconds = max(0, Int(remaining.seconds) + (remaining.attoseconds > 0 ? 1 : 0))
            if self.seconds == 0 { self.finish() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func finish() {
        timer?.invalidate()
        timer = nil
        seconds = 0
        inspection = Trial.Inspection()
        if !previewOpen { theme = theme.settingsOnly }
        do {
            status = try (trial ?? Trial()).restore()
            active = [:]
            offsets.removeAll()
            trial = nil
            if commandLine {
                print(status)
                exit(0)
            }
            checkAvailability()
            refreshScale()
        } catch {
            active = [:]
            status = "备份已保留。\(error.localizedDescription)"
            FileHandle.standardError.write(Data((status + "\n").utf8))
            if commandLine { exit(1) }
            if !visible { showSettings() }
        }
    }
}

private struct Preview: View {
    @ObservedObject var session: Session
    @AppStorage("applyOnLaunch") private var applyOnLaunch = false

    private var title: String {
        if session.preparing != nil { return "正在准备主题" }
        if session.seconds > 0 { return "正在试用本组" }
        if !session.inspection.backupValid { return "主题已启用 · 备份异常" }
        if !session.issues.isEmpty { return "主题已启用 · \(session.issues.count) 项异常" }
        if session.enabled { return "主题已启用" }
        if session.hasTrial || Trial.pending { return "待恢复原指针" }
        return "主题未启用 · 已选 \(session.selected.count) 项"
    }

    var body: some View {
        let groups = CursorGroup.allCases
        let index = groups.firstIndex(of: session.theme.group) ?? 0
        let common = session.theme.group == .common
        let items = session.theme.items(tsundere: session.tsundere)
        let selected = session.selected
        let count = items.filter { selected.contains($0.id) }.count
        let editable = session.canEdit
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title2.bold())
                    if let progress = session.preparing {
                        Text("正在检查第 \(progress.current) / \(progress.total) 组指针…").monospacedDigit()
                    } else if session.loading {
                        Text("正在合成预览…")
                    } else {
                        Text(session.status).foregroundStyle(.secondary).textSelection(.enabled)
                            .lineLimit(2).help(session.status)
                    }
                }
                Spacer()
                if let progress = session.preparing {
                    ProgressView(value: Double(progress.current), total: Double(progress.total)).frame(width: 120)
                } else if session.hasTrial || Trial.pending {
                    Button(session.seconds > 0 ? "立即恢复（\(session.seconds) 秒）" :
                            (session.enabled ? "停用并恢复" : "恢复原指针")) {
                        session.finish()
                    }.keyboardShortcut(.cancelAction).controlSize(.large)
                } else {
                    Button("启用主题") { session.enable() }
                        .buttonStyle(.borderedProminent).tint(.indigo).controlSize(.large)
                        .disabled(!editable || selected.isEmpty)
                }
            }.frame(height: 60)
            Divider()
            HStack {
                Picker("指针模式", selection: $session.animated) {
                    Text("静态").tag(false)
                    Text("动态").tag(true)
                }.frame(width: 184)
                Spacer()
                Picker("常规表情", selection: $session.tsundere) {
                    Text("温和").tag(false)
                    Text("傲娇").tag(true)
                }.frame(width: 184)
                Spacer()
                Picker("指针大小", selection: Binding(get: { session.theme.points }, set: {
                    session.select(points: $0)
                })) {
                    Text("32 pt").tag(32)
                    Text("48 pt").tag(48)
                }.frame(width: 188)
            }
            .pickerStyle(.segmented)
            .disabled(!editable)
            .onChange(of: session.animated) { session.offsets.removeAll() }
            .onChange(of: session.tsundere) { session.offsets.removeAll() }
            Picker("穹妹大小", selection: Binding(get: { session.theme.percent }, set: {
                session.select(percent: $0)
            })) {
                ForEach(Theme.percentages, id: \.self) { percent in
                    Text("\(percent)%").tag(percent)
                }
            }
            .pickerStyle(.segmented)
            .disabled(!editable)
            HStack(spacing: 10) {
                Group {
                    Picker("预览分组", selection: Binding(get: { session.theme.group }, set: {
                        session.select(group: $0)
                    })) {
                        ForEach(groups, id: \.self) { group in
                            Text(group.rawValue).tag(group)
                        }
                    }.frame(width: 198)
                    Button("上一组", systemImage: "chevron.left") {
                        session.select(group: groups[(index + groups.count - 1) % groups.count])
                    }.keyboardShortcut(.leftArrow, modifiers: [])
                    Text("\(index + 1) / \(groups.count)").monospacedDigit()
                    Button("下一组", systemImage: "chevron.right") {
                        session.select(group: groups[(index + 1) % groups.count])
                    }.keyboardShortcut(.rightArrow, modifiers: [])
                }
                .labelStyle(.iconOnly)
                .disabled(session.loading || (session.hasTrial && !session.enabled))
                Spacer()
                if session.enabled {
                    let targets = session.inspection.reapplicable
                    Button("检查指针状态") { session.check() }
                    if !targets.isEmpty {
                        Button("重新应用已还原的 \(targets.count) 项") { session.check(reapplying: targets) }
                    }
                } else {
                    Menu("批量选择") {
                        Button("选中所有分组") { session.selectAll(true) }
                        Button("清空所有分组") { session.selectAll(false) }
                    }.fixedSize().disabled(!editable)
                    Button("本组全局试用 30 秒") {
                        do { try session.start(duration: 30) } catch {
                            session.status = error.localizedDescription
                        }
                    }.disabled(!editable || count == 0)
                }
            }
            TimelineView(.animation(minimumInterval: Motion.interval, paused: !session.animated || !session.visible)) { context in
                HStack(spacing: 12) {
                    ForEach(items) { item in
                        TargetCard(item: item, included: Binding(get: { !session.excluded.contains(item.id.setting) },
                                   set: { session.include(item.id, $0) }), editable: editable,
                                   animated: session.animated, globalFrames: session.issues[item.id] == nil ? session.active[item.id] : nil,
                                   issue: session.issues[item.id],
                                   unavailable: session.unavailable[item.id], time: context.date.timeIntervalSinceReferenceDate,
                                   offset: session.offsets[item.id]) {
                            session.offsets[item.id] = $0
                        }
                    }
                }
            }
            HStack {
                Text(session.hasTrial ? "按 Esc 可恢复原指针，恢复后可更改外观和选择。" :
                        "本组已选 \(count) / \(items.count) 项。启用主题会应用所有分组的选择。")
                Spacer()
                if let notice = session.scaleNotice {
                    Text(notice)
                } else if common || session.theme.group == .editing {
                    Text("文本指针的穹妹最多放大到 125%")
                }
            }.foregroundStyle(.secondary).font(.callout)
            Divider()
            HStack(spacing: 24) {
                Toggle("登录时启动", isOn: Binding(get: {
                    session.login == .enabled || session.login == .requiresApproval
                }, set: session.setLogin))
                .disabled(Bundle.main.bundleURL.pathExtension != "app")
                Toggle("启动时启用主题", isOn: $applyOnLaunch)
                Spacer()
                if session.login == .requiresApproval {
                    Button("在系统设置中允许登录项…") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 18).frame(width: 708)
    }
}

@main
private final class SoraPointer: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let session: Session
    private var window: NSWindow?
    private var statusItem: NSStatusItem?
    private var statusObservation: AnyCancellable?
    private var desktopObservation: AnyCancellable?

    init(scale: Int, group: CursorGroup, defaults: UserDefaults?) throws {
        session = try Session(scale: scale, group: group, defaults: defaults)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        session.login = SMAppService.mainApp.status
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu
        statusObservation = session.$active.combineLatest(session.$inspection).sink { [weak item] active, inspection in
            let title: String
            let symbol: String
            if !inspection.backupValid || !inspection.issues.isEmpty {
                title = inspection.backupValid ? "穹指针 · \(inspection.issues.count) 项异常" : "穹指针 · 备份异常"
                symbol = "exclamationmark.triangle"
            } else {
                title = active.isEmpty ? "穹指针" : "穹指针 · 已启用 \(active.count) 项"
                symbol = active.isEmpty ? "cursorarrow" : "cursorarrow.rays"
            }
            item?.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
            item?.button?.toolTip = title
        }

        let workspace = NSWorkspace.shared.notificationCenter
        desktopObservation = workspace.publisher(for: NSWorkspace.didWakeNotification)
            .merge(with: workspace.publisher(for: NSWorkspace.screensDidWakeNotification),
                   workspace.publisher(for: NSWorkspace.sessionDidBecomeActiveNotification),
                   NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification))
            .debounce(for: .milliseconds(750), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in self?.session.desktopChanged() }

        session.showSettings = { [weak self] in self?.showSettings() }
        if UserDefaults.standard.bool(forKey: "applyOnLaunch"), session.canEdit, !session.selected.isEmpty {
            session.enable()
        } else {
            showSettings()
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let restoring = session.hasTrial || Trial.pending
        let title: String
        if let progress = session.preparing {
            title = "正在准备第 \(progress.current) / \(progress.total) 组…"
        } else if session.seconds > 0 {
            title = "结束试用并恢复"
        } else if session.enabled {
            title = "停用主题并恢复原指针"
        } else {
            title = restoring ? "恢复原指针" : "启用主题"
        }
        let toggle = menu.addItem(withTitle: title, action: restoring ? #selector(stop) : #selector(enable), keyEquivalent: "")
        toggle.target = self
        toggle.isEnabled = restoring || (!session.loading && !session.selected.isEmpty)
        if session.enabled {
            if !session.inspection.backupValid || !session.issues.isEmpty {
                menu.addItem(withTitle: session.checkSummary, action: nil, keyEquivalent: "").isEnabled = false
            }
            menu.addItem(withTitle: "检查指针状态", action: #selector(check), keyEquivalent: "").target = self
            let targets = session.inspection.reapplicable
            if !targets.isEmpty {
                let retry = menu.addItem(withTitle: "重新应用已还原的 \(targets.count) 项",
                                         action: #selector(reapply(_:)), keyEquivalent: "")
                retry.target = self
                retry.representedObject = targets
            }
        }
        if let notice = session.scaleNotice {
            menu.addItem(withTitle: notice, action: nil, keyEquivalent: "").isEnabled = false
        }
        menu.addItem(withTitle: "设置与预览…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出穹指针", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
    }

    @objc private func enable() {
        session.enable()
    }

    @objc private func check() {
        session.check()
    }

    @objc private func reapply(_ sender: NSMenuItem) {
        guard let targets = sender.representedObject as? Set<Role> else { return }
        session.check(reapplying: targets)
    }

    @objc private func stop() {
        guard session.hasTrial || Trial.pending else { return }
        session.finish()
    }

    @objc private func showSettings() {
        if window == nil {
            do {
                try session.preparePreview()
            } catch {
                let alert = NSAlert()
                alert.messageText = "无法打开指针预览"
                alert.informativeText = "\(error.localizedDescription)\n请从安装包重新复制完整的 SoraPointer.app。"
                alert.runModal()
                return
            }
            let window = NSWindow(contentViewController: NSHostingController(rootView: Preview(session: session)))
            self.window = window
            window.delegate = self
            window.title = "穹指针 · 设置与预览"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        session.closePreview()
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        session.visible = window?.occlusionState.contains(.visible) == true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        session.login = SMAppService.mainApp.status
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if session.hasTrial { session.finish() }
        guard session.hasTrial else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "部分指针恢复失败"
        alert.informativeText = session.status
        alert.addButton(withTitle: "返回重试")
        alert.addButton(withTitle: "保留备份并退出")
        return alert.runModal() == .alertFirstButtonReturn ? .terminateCancel : .terminateNow
    }

    @MainActor
    static func main() {
        do {
            let arguments = Array(CommandLine.arguments.dropFirst())
            if arguments == ["check-assets"] {
                for group in CursorGroup.allCases {
                    for points in [32, 48] {
                        for percent in [100, Theme.defaultPercent] {
                            try autoreleasepool {
                                let rendered = try RenderedTheme(points: points, scale: 2, percent: percent, group: group)
                                for asset in rendered.regular + [rendered.alternate].compactMap({ $0 }) where asset.motion == nil {
                                    throw CursorError("\(asset.name) 的 \(points) pt、\(percent)% 动画素材不可用")
                                }
                            }
                        }
                    }
                }
                print("包内静态图、分层素材和动画图集检查通过。")
                return
            }
            let application = NSApplication.shared
            if arguments == ["restore"] {
                print(try Trial().restore())
                return
            }
            let scale = Session.primaryScale ?? 1
            if arguments.first == "check" {
                guard arguments.count <= 2, let percent = Int(arguments.count == 2 ? arguments[1] : String(Theme.defaultPercent)),
                      Theme.percentages.contains(percent) else {
                    throw CursorError("用法：SoraPointer check [100|125|150|175|200]")
                }
                let system = try SystemCursors()
                for points in [32, 48] {
                    for density in [1, 2] {
                        for group in CursorGroup.allCases {
                            try autoreleasepool {
                                let theme = try Theme(RenderedTheme(points: points, scale: density, percent: percent, group: group))
                                for item in theme.regular + [theme.alternate].compactMap({ $0 }) {
                                    guard item.previews.count == 120 else { throw CursorError("\(item.label) 动画不可用") }
                                    print("\(points) pt @\(density)x \(percent)%", item.asset.name, item.asset.cursor.size, item.preview.hotSpot, item.previews.count, "帧")
                                }
                                for tsundere in theme.alternate == nil ? [false] : [false, true] {
                                    let items = theme.items(tsundere: tsundere)
                                    for animated in [false, true] {
                                        let plan = system.prepare(items.map(\.asset), animated: animated)
                                        for item in items {
                                            let result = plan.frames[item.id].map { "\(item.id.names.joined(separator: ", ")) \($0) 帧" }
                                                ?? "仅窗口，\(plan.unavailable[item.id] ?? "预检未通过")"
                                            print(group.rawValue, item.asset.name, animated ? "动态" : "静态", result)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                return
            }
            var group = CursorGroup.common
            var duration: Int?
            let animated = arguments.dropFirst(2).first == "motion"
            if !arguments.isEmpty {
                let options = arguments.dropFirst(animated ? 3 : 2)
                let groups = CursorGroup.allCases
                guard arguments.first == "trial", arguments.count >= 2, let seconds = Int(arguments[1]),
                      (1...60).contains(seconds), options.count <= 1,
                      let number = Int(options.first ?? "1"), (1...groups.count).contains(number) else {
                    throw CursorError("用法：SoraPointer [check-assets | check [比例] | trial 1…60 [motion] [组号 1…\(groups.count)] | restore]")
                }
                duration = seconds
                group = groups[number - 1]
            }
            let app = try SoraPointer(scale: scale, group: group, defaults: duration == nil ? .standard : nil)
            app.session.observeExits()
            if let duration {
                app.session.animated = animated
                try app.session.start(duration: duration)
                print("\(app.session.status) \(duration) 秒后自动恢复，按 Control-C 提前结束。")
                fflush(stdout)
                withExtendedLifetime(app) { RunLoop.main.run() }
                app.session.finish()
                return
            }
            application.delegate = app
            application.setActivationPolicy(.accessory)
            let menu = NSMenu()
            let actions = NSMenu()
            actions.addItem(withTitle: "设置与预览…", action: #selector(showSettings), keyEquivalent: ",").target = app
            actions.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
            actions.addItem(withTitle: "退出穹指针", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            let appMenu = NSMenuItem()
            appMenu.submenu = actions
            menu.addItem(appMenu)
            application.mainMenu = menu
            withExtendedLifetime(app) { application.run() }
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
            exit(1)
        }
    }
}
