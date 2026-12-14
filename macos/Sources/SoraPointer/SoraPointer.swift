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

private struct TargetCard: View {
    let item: Theme.Item
    let animated: Bool
    let globalFrames: Int?
    let time: Double
    let offset: CGPoint?
    let report: (CGPoint) -> Void

    private var preview: NSCursor {
        guard animated, globalFrames != 1, let motion = item.motion else { return item.preview }
        return motion.preview(at: time, compact: globalFrames == motion.samples.count)
    }

    private var cursor: NSCursor {
        guard globalFrames != nil else { return preview }
        switch item.id {
        case .default: return .arrow
        case .pointer: return .pointingHand
        case .text: return .iBeam
        case .wait: return preview
        }
    }

    private var mode: String {
        let scope = globalFrames == nil ? "窗口" : "全局"
        let frames = globalFrames ?? (item.motion?.previews.count ?? 1)
        if !animated { return "\(scope) · 静态" }
        return frames == 1 ? "\(scope) · 回退静态" : "\(scope) · \(frames) 帧"
    }

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: preview.image).frame(height: 48)
            Text(item.label).font(.headline)
            Text(mode).font(.caption).foregroundStyle(.secondary)
            ZStack {
                Circle().stroke(.indigo.opacity(0.2)).frame(width: 48)
                Circle().stroke(.indigo.opacity(0.6)).frame(width: 24)
                Circle().fill(.indigo).frame(width: 4)
                if let offset {
                    Circle().fill(.orange).frame(width: 4).offset(x: offset.x, y: offset.y)
                }
            }
            .frame(maxWidth: .infinity).frame(height: 80)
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
    @Published var points = 48
    @Published var animated = true
    @Published var tsundere = false
    @Published var offsets: [Role: CGPoint] = [:]
    @Published var active: [Role: Int] = [:]
    @Published var seconds = 0
    @Published var status = Trial.pending ? "检测到上次试用的备份，请先恢复。" : "将指针移入圆环，点击后可查看落点距圆心的横纵偏差。"
    private var trial: Trial?
    private var timer: Timer?
    private var signals: [DispatchSourceSignal] = []
    var commandLine = false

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

    func start(_ theme: Theme, duration: Int) throws {
        let trial = try Trial()
        let items = theme.items(tsundere: tsundere)
        active = try trial.begin(items, animated: animated)
        self.trial = trial
        offsets.removeAll()
        seconds = duration
        let local = items.filter { active[$0.id] == nil }.map(\.label)
        let counts = items.compactMap { item in active[item.id].map { "\(item.label) \($0) 帧" } }
        status = "全局试用中，\(counts.joined(separator: "、"))。"
        if !local.isEmpty { status += "\(local.joined(separator: "、"))仅在窗口预览。" }
        let deadline = Date().addingTimeInterval(Double(duration))
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.seconds = max(0, Int(ceil(deadline.timeIntervalSinceNow)))
            if self.seconds == 0 { self.finish() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func finish() {
        timer?.invalidate()
        timer = nil
        seconds = 0
        do {
            status = try (trial ?? Trial()).restore()
            active = [:]
            offsets.removeAll()
            trial = nil
            if commandLine {
                print(status)
                exit(0)
            }
        } catch {
            status = "备份已保留。\(error.localizedDescription)"
            FileHandle.standardError.write(Data((status + "\n").utf8))
            if commandLine { exit(1) }
        }
    }
}

private struct Preview: View {
    @ObservedObject var session: Session
    let small: Theme
    let standard: Theme

    private var theme: Theme { session.points == 32 ? small : standard }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("指针试用").font(.title2.bold())
                Spacer()
                Picker("指针模式", selection: $session.animated) {
                    Text("静态").tag(false)
                    Text("动态").tag(true)
                }.labelsHidden().frame(width: 120)
                Spacer()
                Picker("常规表情", selection: $session.tsundere) {
                    Text("温和").tag(false)
                    Text("傲娇").tag(true)
                }.frame(width: 178)
                Spacer()
                Picker("显示大小", selection: $session.points) {
                    Text("32 pt").tag(32)
                    Text("48 pt").tag(48)
                }.labelsHidden().frame(width: 140)
            }
            .pickerStyle(.segmented)
            .disabled(!session.active.isEmpty)
            .onChange(of: session.points) { session.offsets.removeAll() }
            .onChange(of: session.animated) { session.offsets.removeAll() }
            .onChange(of: session.tsundere) { session.offsets.removeAll() }
            let items = theme.items(tsundere: session.tsundere)
            TimelineView(.animation(minimumInterval: Motion.interval, paused: !session.animated)) { context in
                HStack(spacing: 12) {
                    ForEach(items) { item in
                        TargetCard(item: item, animated: session.animated, globalFrames: session.active[item.id],
                                   time: context.date.timeIntervalSinceReferenceDate, offset: session.offsets[item.id]) {
                            session.offsets[item.id] = $0
                        }
                    }
                }
            }
            Text(session.status).foregroundStyle(.secondary).textSelection(.enabled).lineLimit(2, reservesSpace: true)
            HStack {
                Text("试用期间可切换到其他应用，退出时自动恢复。").font(.callout)
                Spacer()
                if !session.active.isEmpty || Trial.pending {
                    Button(session.seconds > 0 ? "立即恢复（\(session.seconds) 秒）" : "恢复原指针") {
                        session.finish()
                    }.keyboardShortcut(.cancelAction)
                } else {
                    Button("全局试用 30 秒") {
                        do { try session.start(theme, duration: 30) } catch {
                            session.status = error.localizedDescription
                        }
                    }.buttonStyle(.borderedProminent).tint(.indigo)
                }
            }
        }
        .padding(24).frame(width: 660)
    }
}

@main
private final class SoraPointer: NSObject, NSApplicationDelegate {
    private let session = Session()
    private var window: NSWindow?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if !session.active.isEmpty { session.finish() }
        guard !session.active.isEmpty else { return .terminateNow }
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
            let app = SoraPointer()
            let arguments = Array(CommandLine.arguments.dropFirst())
            if arguments == ["restore"] {
                print(try Trial().restore())
                return
            }
            let scale = NSScreen.main?.backingScaleFactor == 2 ? 2 : 1
            if arguments == ["check"] {
                let system = try SystemCursors()
                for points in [32, 48] {
                    for density in [1, 2] {
                        let theme = try Theme(points: points, scale: density)
                        let items = theme.items(tsundere: false)
                        let variants = items + theme.items(tsundere: true).filter { $0.id == .default }
                        for item in variants {
                            guard let motion = item.motion else { throw CursorError("\(item.label) 动画不可用") }
                            print("\(points) pt @\(density)x", item.id.rawValue, item.preview.hotSpot, motion.previews.count, "帧")
                        }
                        for animated in [false, true] {
                            let changes = try system.prepare(items, animated: animated)
                            print(animated ? "动态" : "静态", changes.map { "\($0.name) \($0.replacement.frames) 帧" })
                        }
                    }
                }
                return
            }
            let theme = try Theme(points: 48, scale: scale)
            app.session.observeExits()
            if arguments.first == "trial", arguments.count == 2 || (arguments.count == 3 && arguments[2] == "motion"),
               let duration = Int(arguments[1]), (1...60).contains(duration) {
                app.session.commandLine = true
                app.session.animated = arguments.count == 3
                try app.session.start(theme, duration: duration)
                print("\(app.session.status) \(duration) 秒后自动恢复，按 Control-C 提前结束。")
                fflush(stdout)
                withExtendedLifetime(app) { RunLoop.main.run() }
                app.session.finish()
                return
            }
            guard arguments.isEmpty else { throw CursorError("用法：SoraPointer [check | trial 1…60 [motion] | restore]") }
            let application = NSApplication.shared
            application.delegate = app
            application.setActivationPolicy(.regular)
            let menu = NSMenu()
            let actions = NSMenu()
            actions.addItem(withTitle: "退出穹指针", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            let appMenu = NSMenuItem()
            appMenu.submenu = actions
            menu.addItem(appMenu)
            application.mainMenu = menu
            let small = try Theme(points: 32, scale: scale)
            let controller = NSHostingController(rootView: Preview(session: app.session, small: small, standard: theme))
            let window = NSWindow(contentViewController: controller)
            app.window = window
            window.title = "穹指针 · Sora Pointer"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            window.makeKeyAndOrderFront(nil)
            application.activate()
            withExtendedLifetime(app) { application.run() }
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
            exit(1)
        }
    }
}
