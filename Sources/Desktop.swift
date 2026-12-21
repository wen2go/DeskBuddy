import AppKit
import SwiftUI
import Combine

private struct Pet: View {
    @ObservedObject var model: Reminders
    var body: some View {
        LiveDragon(pose: model.pose)
            .shadow(color: .black.opacity(0.14), radius: 2, y: 2)
            .padding(2)
    }
}

private class FirstClick<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class PetHost: FirstClick<Pet> {
    var open: () -> Void = {}
    var move: (NSPoint) -> Void = { _ in }
    private var start = NSPoint.zero
    private var origin = NSPoint.zero
    private var dragged = false

    override func hitTest(_ point: NSPoint) -> NSView? { bounds.contains(point) ? self : nil }
    override func mouseDown(with event: NSEvent) {
        dragged = false
        start = NSEvent.mouseLocation
        origin = PetLayout.anchor(of: window?.frame ?? .zero)
    }
    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - start.x, dy = mouse.y - start.y
        if !dragged && hypot(dx, dy) < 4 { return }
        dragged = true
        move(.init(x: origin.x+dx, y: origin.y+dy))
    }
    override func mouseUp(with event: NSEvent) {
        if dragged, let window {
            // Keep the full-size origin in preferences, even when dragging the mini pet.
            let origin = NSPoint(x: window.frame.midX - PetLayout.fullSide/2, y: window.frame.minY)
            UserDefaults.standard.set(NSStringFromPoint(origin), forKey: "petPosition")
        } else { open() }
    }
    override func rightMouseDown(with event: NSEvent) {
        if let menu { NSMenu.popUpContextMenu(menu, with: event, for: self) }
    }
}

@MainActor
final class Desktop: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let model = Reminders()
    private var status: NSStatusItem!
    private var dashboard: NSWindow!
    private var pet: NSPanel!
    private var bubble: NSPanel!
    private var timer: Timer?
    private var observer: AnyCancellable?

    private func panel<Content: View>(_ host: NSHostingView<Content>, size: NSSize) -> NSPanel {
        let window = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        window.becomesKeyOnlyIfNeeded = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: size)
        window.contentView = host
        return window
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关闭面板", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: "退出工位搭子", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let main = NSMenu()
        let root = NSMenuItem()
        root.submenu = appMenu
        main.addItem(root)
        let edit = NSMenuItem()
        let commands = NSMenu(title: "编辑")
        commands.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        commands.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        commands.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        commands.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.submenu = commands
        main.addItem(edit)
        NSApp.mainMenu = main

        let menu = NSMenu()
        menu.delegate = self
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "工位搭子")
        status.button?.toolTip = "工位搭子"
        status.menu = menu
        menuNeedsUpdate(menu)

        let view = NSHostingView(rootView: Dashboard(model: model))
        dashboard = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize),
                             styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        dashboard.title = "工位搭子"
        dashboard.titlebarAppearsTransparent = true
        dashboard.appearance = NSAppearance(named: .aqua)
        dashboard.backgroundColor = NSColor(red: 0.965, green: 0.973, blue: 0.961, alpha: 1)
        dashboard.isReleasedWhenClosed = false
        dashboard.delegate = self
        dashboard.contentView = view
        dashboard.center()

        let host = PetHost(rootView: Pet(model: model))
        host.menu = menu
        host.toolTip = "奶龙 · 单击打开，拖动换位置，右键更多操作"
        host.open = { [weak self] in self?.openPanel() }
        host.move = { [weak self] point in self?.place(point) }
        pet = panel(host, size: NSSize(width: PetLayout.fullSide, height: PetLayout.fullSide))
        pet.hasShadow = false
        bubble = panel(FirstClick(rootView: ReminderCard(model: model)), size: ReminderCard.size)
        bubble.hasShadow = true
        placeAtSavedPosition()
        observer = model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.sync() }
        NotificationCenter.default.addObserver(self, selector: #selector(updateTime),
            name: NSWindow.didChangeOcclusionStateNotification, object: dashboard)
        openPanel()
        sync()

        let workspace = NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(woke(_:)), name: event, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(displayChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc private func updateTime(_ sender: Any? = nil) { model.tick(Date()) }
    @objc private func woke(_ notification: Notification) { model.tick(Date(), wake: true) }
    @objc private func displayChanged(_ notification: Notification) { placeAtSavedPosition() }

    private func placeAtSavedPosition() {
        let point = UserDefaults.standard.string(forKey: "petPosition").map { value in
            let origin = NSPointFromString(value)
            return NSPoint(x: origin.x + PetLayout.fullSide/2, y: origin.y)
        }
        place(point)
    }

    private func place(_ point: NSPoint?) {
        guard let main = NSScreen.main else { return }
        let screen = point.flatMap { p in NSScreen.screens.first { $0.frame.contains(p) } }
        let visible = (screen ?? main).visibleFrame.insetBy(dx: 6, dy: 6)
        let layout = PetLayout(anchor: screen == nil ? nil : point, side: pet.frame.width,
                               card: bubble.frame.size, visible: visible)
        pet.setFrameOrigin(layout.pet)
        bubble.setFrameOrigin(layout.bubble)
    }

    private func sync() {
        let side = PetLayout.side(at: model.petPercent)
        if side > 0 && pet.frame.width != side {
            pet.setContentSize(NSSize(width: side, height: side))
            placeAtSavedPosition()
        }
        if model.showPet != pet.isVisible {
            if model.showPet { pet.orderFrontRegardless() } else { pet.orderOut(nil) }
        }
        let showCard = model.active != nil || model.preparing != nil
        if showCard != bubble.isVisible {
            if showCard { bubble.orderFrontRegardless() } else { bubble.orderOut(nil) }
        }

        let date = model.nextTick(panelVisible: dashboard.occlusionState.contains(.visible))
        if timer?.isValid == true && timer?.fireDate == date { return }
        timer?.invalidate()
        let tick = Timer(fireAt: date, interval: 0, target: self, selector: #selector(updateTime),
                         userInfo: nil, repeats: false)
        tick.tolerance = model.active?.activity.pelvicTraining == true ? 0.01 : 0.1
        RunLoop.main.add(tick, forMode: .common)
        timer = tick
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // Closing discards animations installed while the dashboard is off screen.
        sender.orderOut(nil)
        return false
    }

    @objc private func openPanel() {
        updateTime()
        if dashboard.isMiniaturized { dashboard.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        dashboard.makeKeyAndOrderFront(nil)
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openPanel()
        return true
    }
    @objc private func pause() { updateTime(); model.togglePause() }
    @objc private func visibility() { model.hideIdle(!model.prefs.hideIdle) }
    @objc private func demo(_ item: NSMenuItem) {
        updateTime()
        if let kind = item.representedObject as? Slot, model.slots.contains(kind), let activity = model.planned(kind) { model.start(activity, preparingAt: model.now) }
    }
    @objc private func complete() { model.finish(.done) }
    @objc private func later() { model.finish(.later) }
    @objc private func skip() { model.finish(.skip) }
    @objc private func resetPosition() {
        UserDefaults.standard.removeObject(forKey: "petPosition")
        place(nil)
    }
    func menuNeedsUpdate(_ menu: NSMenu) {
        updateTime()
        menu.removeAllItems()
        @discardableResult func item(_ title: String, _ action: Selector) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            return item
        }
        item("打开工位搭子", #selector(openPanel))
        menu.addItem(.separator())
        if let s = model.active {
            item("完成 · " + s.activity.name, #selector(complete))
            if model.canSnooze { item("5 分钟后再提醒", #selector(later)) }
            item("跳过本次", #selector(skip))
        } else {
            for kind in model.slots {
                if let activity = model.planned(kind) {
                    item("现在 · " + activity.name, #selector(demo(_:))).representedObject = kind
                }
            }
        }
        menu.addItem(.separator())
        item(model.paused ? "恢复提醒" : "暂停 1 小时", #selector(pause))
        item(model.prefs.hideIdle ? "平时也显示桌宠" : "只在提醒时显示", #selector(visibility))
        item("移回屏幕右下角", #selector(resetPosition))
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出工位搭子", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }
}
