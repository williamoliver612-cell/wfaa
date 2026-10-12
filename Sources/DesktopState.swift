import SwiftUI
import Combine
import WebKit
import UIKit

/// Para onde vai o que é digitado.
enum KeyboardTarget: Equatable {
    case idle
    case address(UUID)
    case web(UUID)
    case note(UUID)

    var windowID: UUID? {
        switch self {
        case .address(let id), .web(let id): return id
        default: return nil
        }
    }
}

/// Cursor separado do resto do estado para não redesenhar a tela toda a cada movimento.
final class PointerModel: ObservableObject {
    @Published var position = CGPoint(x: 960, y: 540)
    @Published var pressed = false

    func flash() {
        pressed = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.pressed = false
        }
    }
}

/// Item posicionado na tela (usado para desenhar e para saber onde o clique caiu).
struct Placed<T>: Identifiable {
    let id: Int
    let item: T
    let rect: CGRect
}

/// Medidas da interface.
enum M {
    static let menuBar: CGFloat = 30
    static let titleBar: CGFloat = 52
    static let resize: CGFloat = 20
    static let minWindow = CGSize(width: 380, height: 320)

    static let dockIcon: CGFloat = 56
    static let dockPad: CGFloat = 9
    static let dockSpacing: CGFloat = 10
    static let dockGap: CGFloat = 8
    static var dockHeight: CGFloat { dockIcon + dockPad * 2 + 4 }
    static var dockReserve: CGFloat { dockHeight + dockGap + 6 }

    static let menuWidth: CGFloat = 270
    static let menuItem: CGFloat = 28
    static let menuSeparator: CGFloat = 11

    static let launchColumns = 7
    static let launchCell = CGSize(width: 150, height: 150)
    static let launchIcon: CGFloat = 92
}

/// Áreas de uma janela estilo macOS.
enum WinGeo {
    static func title(_ f: CGRect) -> CGRect {
        CGRect(x: f.minX, y: f.minY, width: f.width, height: M.titleBar)
    }
    /// 0 = fechar (vermelho), 1 = minimizar (amarelo), 2 = ampliar (verde)
    static func light(_ f: CGRect, _ i: Int) -> CGRect {
        CGRect(x: f.minX + 12 + CGFloat(i) * 20, y: f.minY + (M.titleBar - 20) / 2, width: 20, height: 20)
    }
    static func lights(_ f: CGRect) -> CGRect {
        CGRect(x: f.minX + 12, y: f.minY + (M.titleBar - 20) / 2, width: 60, height: 20)
    }
    static func back(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 86, y: f.minY + 12, width: 28, height: 28) }
    static func forward(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 118, y: f.minY + 12, width: 28, height: 28) }
    static func address(_ f: CGRect) -> CGRect {
        let left = f.minX + 158
        let right = f.maxX - 16
        let available = max(60, right - left)
        let width = min(620, available)
        let x = f.width > 760 ? min(max(left, f.midX - width / 2), right - width) : left
        return CGRect(x: x, y: f.minY + 11, width: width, height: 30)
    }
    static func reload(_ f: CGRect) -> CGRect {
        let a = address(f)
        return CGRect(x: a.maxX - 30, y: a.minY + 1, width: 28, height: 28)
    }
    static func content(_ f: CGRect) -> CGRect {
        CGRect(x: f.minX, y: f.minY + M.titleBar, width: f.width, height: max(0, f.height - M.titleBar))
    }
    static func resize(_ f: CGRect) -> CGRect {
        CGRect(x: f.maxX - M.resize, y: f.maxY - M.resize, width: M.resize, height: M.resize)
    }
}

enum DockItem: Hashable {
    case launchpad
    case app(String)
    case separator
}

struct MenuEntry: Identifiable {
    let id: String
    let title: String
    let symbol: String
    var isSeparator: Bool { id.hasPrefix("sep") }
}

final class DesktopState: ObservableObject {
    static let shared = DesktopState()

    // Sessão atual
    @Published var windows: [WindowModel] = []
    @Published var zOrder: [UUID] = []                 // último = janela da frente
    @Published var keyboardTarget: KeyboardTarget = .idle
    @Published var externalConnected = false
    @Published var screenSize = CGSize(width: 1920, height: 1080)
    @Published var launchpadOpen = false
    @Published var systemMenuOpen = false

    // Personalização (salva)
    @Published var wallpaper: WallpaperChoice = .preset("aurora")
    @Published var wallpaperImage: UIImage?
    @Published var widgets: [WidgetItem] = []
    @Published var pinnedAppIDs: [String] = AppCatalog.defaultDock
    @Published var customApps: [CustomAppData] = []
    @Published var cursorSpeed: Double = 1.0
    @Published var weatherCity = "São Paulo"

    /// Pede ao iPhone para abrir a tela de Ajustes.
    let openPhoneSettings = PassthroughSubject<Void, Never>()
    let pointer = PointerModel()

    static let systemMenu: [MenuEntry] = [
        MenuEntry(id: "launchpad", title: "Launchpad", symbol: "square.grid.3x3.fill"),
        MenuEntry(id: "desktop", title: "Mostrar Área de Trabalho", symbol: "menubar.rectangle"),
        MenuEntry(id: "closeAll", title: "Fechar Todas as Janelas", symbol: "xmark.square"),
        MenuEntry(id: "sep1", title: "", symbol: ""),
        MenuEntry(id: "settings", title: "Ajustes do Sistema…", symbol: "gearshape"),
    ]

    private enum DragMode {
        case none
        case move(WindowModel, CGSize)
        case resize(WindowModel)
        case widget(UUID, CGSize)
    }
    private var drag: DragMode = .none
    private var saveTimer: Timer?
    private var lastSaved: Data?

    private init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        restoreSession()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.saveSession()
        }
    }

    var apps: [DeskApp] { AppCatalog.builtIn + customApps.compactMap { AppCatalog.make(from: $0) } }
    func app(_ id: String) -> DeskApp? { apps.first(where: { $0.id == id }) }

    private func animate(_ changes: () -> Void) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { changes() }
    }

    // MARK: - Sessão (salvar e retomar)

    static func defaultWidgets() -> [WidgetItem] {
        let top = M.menuBar + 24
        return [
            WidgetItem(kind: .clock, origin: CGPoint(x: 24, y: top)),
            WidgetItem(kind: .calendar, origin: CGPoint(x: 204, y: top)),
            WidgetItem(kind: .weather, origin: CGPoint(x: 24, y: top + 180)),
            WidgetItem(kind: .battery, origin: CGPoint(x: 204, y: top + 180)),
            WidgetItem(kind: .notes, origin: CGPoint(x: 24, y: top + 360)),
        ]
    }

    private func restoreSession() {
        guard let s = SessionStore.load() else {
            widgets = DesktopState.defaultWidgets()
            return
        }
        wallpaper = s.wallpaper
        if case .photo = s.wallpaper {
            wallpaperImage = UIImage(contentsOfFile: SessionStore.wallpaperURL.path)
        }
        widgets = s.widgets
        pinnedAppIDs = s.pinned
        customApps = s.customApps
        cursorSpeed = s.cursorSpeed
        weatherCity = s.weatherCity

        for snap in s.windows {
            guard let found = self.app(snap.appID) else { continue }
            let url = snap.url.flatMap { URL(string: $0) }
            let w = WindowModel(app: found, frame: snap.frame, maximized: snap.maximized, url: url)
            w.restoreFrame = snap.restoreFrame
            w.isMinimized = snap.minimized
            windows.append(w)
            zOrder.append(w.id)
        }
    }

    private func makeSnapshot() -> SessionSnapshot {
        var s = SessionSnapshot()
        s.wallpaper = wallpaper
        s.widgets = widgets
        s.pinned = pinnedAppIDs
        s.customApps = customApps
        s.cursorSpeed = cursorSpeed
        s.weatherCity = weatherCity
        s.windows = zOrder.compactMap { window($0) }.map { w in
            WindowSnapshot(appID: w.app.id, url: w.currentURLString, frame: w.frame,
                           restoreFrame: w.restoreFrame, maximized: w.isMaximized, minimized: w.isMinimized)
        }
        return s
    }

    func saveSession() {
        guard let data = try? JSONEncoder().encode(makeSnapshot()), data != lastSaved else { return }
        lastSaved = data
        try? data.write(to: SessionStore.sessionURL, options: .atomic)
    }

    // MARK: - Personalização

    func setWallpaperPreset(_ id: String) {
        wallpaper = .preset(id)
    }

    func setWallpaperPhoto(_ data: Data) {
        guard let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.9) else { return }
        try? jpeg.write(to: SessionStore.wallpaperURL, options: .atomic)
        wallpaperImage = image
        wallpaper = .photo
    }

    func addWidget(_ kind: WidgetKind) {
        let size = kind.size
        let origin = CGPoint(x: workArea.midX - size.width / 2, y: workArea.minY + 40)
        animate { widgets.append(WidgetItem(kind: kind, origin: origin)) }
    }

    func removeWidget(_ id: UUID) {
        if keyboardTarget == .note(id) { setTarget(.idle) }
        animate { widgets.removeAll { $0.id == id } }
    }

    func togglePin(_ appID: String) {
        if let i = pinnedAppIDs.firstIndex(of: appID) {
            pinnedAppIDs.remove(at: i)
        } else {
            pinnedAppIDs.append(appID)
        }
    }

    func addCustomApp(name: String, address: String, vertical: Bool) {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if !text.hasPrefix("http://") && !text.hasPrefix("https://") { text = "https://" + text }
        guard let url = URL(string: text), let host = url.host else { return }
        let cleanName = name.trimmingCharacters(in: .whitespaces)
        let custom = CustomAppData(id: "custom-" + UUID().uuidString, name: cleanName.isEmpty ? host : cleanName,
                                   url: url.absoluteString, vertical: vertical)
        customApps.append(custom)
        pinnedAppIDs.append(custom.id)
    }

    func removeCustomApp(_ id: String) {
        windows.filter { $0.app.id == id }.forEach { close($0) }
        pinnedAppIDs.removeAll { $0 == id }
        customApps.removeAll { $0.id == id }
    }

    func resetLayout() {
        widgets = DesktopState.defaultWidgets()
        pinnedAppIDs = AppCatalog.defaultDock
        wallpaper = .preset("aurora")
        cursorSpeed = 1.0
    }

    // MARK: - Geometria

    var workArea: CGRect {
        CGRect(x: 0, y: M.menuBar, width: screenSize.width,
               height: max(200, screenSize.height - M.menuBar - M.dockReserve))
    }
    var menuBarFrame: CGRect { CGRect(x: 0, y: 0, width: screenSize.width, height: M.menuBar) }
    var logoFrame: CGRect { CGRect(x: 4, y: 0, width: 50, height: M.menuBar) }

    var systemMenuFrame: CGRect {
        let h = DesktopState.systemMenu.reduce(CGFloat(12)) { $0 + ($1.isSeparator ? M.menuSeparator : M.menuItem) }
        return CGRect(x: 8, y: M.menuBar + 2, width: M.menuWidth, height: h)
    }

    func systemMenuEntries() -> [Placed<MenuEntry>] {
        let m = systemMenuFrame
        var y = m.minY + 6
        var out: [Placed<MenuEntry>] = []
        for (i, entry) in DesktopState.systemMenu.enumerated() {
            let h = entry.isSeparator ? M.menuSeparator : M.menuItem
            out.append(Placed(id: i, item: entry, rect: CGRect(x: m.minX + 6, y: y, width: m.width - 12, height: h)))
            y += h
        }
        return out
    }

    var dockItems: [DockItem] {
        var items: [DockItem] = [.launchpad]
        let pinned = pinnedAppIDs.filter { app($0) != nil }
        items += pinned.map { DockItem.app($0) }
        var running: [String] = []
        for w in windows where !pinned.contains(w.app.id) && !running.contains(w.app.id) {
            running.append(w.app.id)
        }
        if !running.isEmpty {
            items.append(.separator)
            items += running.map { DockItem.app($0) }
        }
        return items
    }

    private func dockWidth(_ item: DockItem) -> CGFloat {
        item == .separator ? 1 : M.dockIcon
    }

    var dockFrame: CGRect {
        let items = dockItems
        let content = items.map { dockWidth($0) }.reduce(0, +) + CGFloat(max(0, items.count - 1)) * M.dockSpacing
        let width = content + M.dockPad * 2
        return CGRect(x: (screenSize.width - width) / 2, y: screenSize.height - M.dockGap - M.dockHeight,
                      width: width, height: M.dockHeight)
    }

    func dockPlaced() -> [Placed<DockItem>] {
        let d = dockFrame
        var x = d.minX + M.dockPad
        var out: [Placed<DockItem>] = []
        for (i, item) in dockItems.enumerated() {
            let w = dockWidth(item)
            let h = item == .separator ? M.dockIcon * 0.7 : M.dockIcon
            out.append(Placed(id: i, item: item, rect: CGRect(x: x, y: d.minY + M.dockPad + (M.dockIcon - h) / 2, width: w, height: h)))
            x += w + M.dockSpacing
        }
        return out
    }

    func launchpadPlaced() -> [Placed<DeskApp>] {
        let list = apps
        let cols = min(M.launchColumns, max(1, list.count))
        let rows = Int(ceil(Double(list.count) / Double(cols)))
        let gridW = CGFloat(cols) * M.launchCell.width
        let gridH = CGFloat(rows) * M.launchCell.height
        let ox = (screenSize.width - gridW) / 2
        let oy = max(M.menuBar + 60, (screenSize.height - gridH) / 2 - 30)
        return list.enumerated().map { i, a in
            Placed(id: i, item: a, rect: CGRect(x: ox + CGFloat(i % cols) * M.launchCell.width,
                                               y: oy + CGFloat(i / cols) * M.launchCell.height,
                                               width: M.launchCell.width, height: M.launchCell.height))
        }
    }

    func widgetFrame(_ w: WidgetItem) -> CGRect { CGRect(origin: w.origin, size: w.kind.size) }

    func updateScreen(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        if size != screenSize { screenSize = size }
        let area = workArea
        for w in windows {
            if w.isMaximized {
                w.frame = area
            } else {
                var f = w.frame
                f.size.width = min(f.width, area.width)
                f.size.height = min(f.height, area.height)
                f.origin.x = min(max(area.minX - f.width + 120, f.minX), area.maxX - 120)
                f.origin.y = min(max(area.minY, f.minY), area.maxY - 60)
                if f != w.frame { w.frame = f }
            }
        }
        let c = clamped(pointer.position)
        if c != pointer.position { pointer.position = c }
    }

    // MARK: - Janelas

    var frontToBack: [WindowModel] {
        zOrder.reversed().compactMap { id in windows.first(where: { $0.id == id }) }
    }
    var frontWindow: WindowModel? { frontToBack.first(where: { !$0.isMinimized }) }
    func isFront(_ w: WindowModel) -> Bool { frontWindow?.id == w.id }
    func window(_ id: UUID) -> WindowModel? { windows.first(where: { $0.id == id }) }
    func zIndex(of w: WindowModel) -> Double { Double((zOrder.firstIndex(of: w.id) ?? 0) + 1) }
    func isRunning(_ appID: String) -> Bool { windows.contains(where: { $0.app.id == appID }) }

    func open(_ a: DeskApp) {
        systemMenuOpen = false
        let area = workArea
        let cascade = CGFloat(windows.count % 6) * 26
        let model: WindowModel
        switch a.orientation {
        case .landscape:
            let w = min(1320, area.width - 120)
            let h = min(820, area.height - 60)
            model = WindowModel(app: a, frame: area, maximized: true)
            model.restoreFrame = CGRect(x: area.midX - w / 2 + cascade, y: area.minY + 30 + cascade, width: w, height: h)
        case .portrait:
            let h = min(900, area.height - 20)
            let w: CGFloat = 430
            model = WindowModel(app: a, frame: CGRect(x: area.midX - w / 2 + cascade,
                                                      y: area.minY + max(10, (area.height - h) / 2),
                                                      width: w, height: h), maximized: false)
        }
        animate {
            windows.append(model)
            zOrder.append(model.id)
        }
        setTarget(.idle)
        if a.id == "navegador" { beginAddressEdit(model) }
    }

    func close(_ w: WindowModel) {
        if keyboardTarget.windowID == w.id { setTarget(.idle) }
        animate {
            windows.removeAll { $0.id == w.id }
            zOrder.removeAll { $0 == w.id }
        }
        w.teardown()
    }

    func closeAll() {
        setTarget(.idle)
        let all = windows
        animate {
            windows = []
            zOrder = []
        }
        all.forEach { $0.teardown() }
    }

    func focus(_ w: WindowModel) {
        if w.isMinimized { animate { w.isMinimized = false } }
        if zOrder.last != w.id {
            zOrder.removeAll { $0 == w.id }
            zOrder.append(w.id)
        }
        objectWillChange.send()
    }

    func minimize(_ w: WindowModel) {
        if keyboardTarget.windowID == w.id { setTarget(.idle) }
        animate { w.isMinimized = true }
        objectWillChange.send()
    }

    func maximize(_ w: WindowModel) {
        guard !w.isMaximized else { return }
        w.restoreFrame = w.frame
        animate {
            w.frame = workArea
            w.isMaximized = true
        }
    }

    func toggleMaximize(_ w: WindowModel) {
        if w.isMaximized {
            animate {
                w.isMaximized = false
                w.frame = w.restoreFrame
            }
        } else {
            maximize(w)
        }
    }

    func toggleLaunchpad() {
        systemMenuOpen = false
        setTarget(.idle)
        animate { launchpadOpen.toggle() }
    }

    func goBackInFrontWindow() {
        guard let w = frontWindow, w.webView.canGoBack else { return }
        w.webView.goBack()
    }

    private func perform(_ menuID: String) {
        switch menuID {
        case "launchpad": toggleLaunchpad()
        case "desktop": windows.forEach { minimize($0) }
        case "closeAll": closeAll()
        case "settings": openPhoneSettings.send()
        default: break
        }
    }

    // MARK: - Teclado

    func setTarget(_ target: KeyboardTarget) {
        if case .address(let id) = keyboardTarget, target != keyboardTarget, let w = window(id) {
            w.isEditingAddress = false
            w.addressReplaceOnType = false
            w.addressText = w.webView.url?.absoluteString ?? w.addressText
        }
        if keyboardTarget != target { keyboardTarget = target }
    }

    private func beginAddressEdit(_ w: WindowModel) {
        setTarget(.address(w.id))
        w.isEditingAddress = true
        w.addressReplaceOnType = true
    }

    func typeText(_ text: String) {
        switch keyboardTarget {
        case .idle:
            break
        case .address(let id):
            guard let w = window(id) else { return }
            if w.addressReplaceOnType {
                w.addressText = ""
                w.addressReplaceOnType = false
            }
            if let newline = text.firstIndex(of: "\n") {
                w.addressText += String(text[..<newline])
                let destination = w.addressText
                setTarget(.idle)
                w.navigate(to: destination)
            } else {
                w.addressText += text
            }
        case .web(let id):
            guard let w = window(id) else { return }
            let parts = text.components(separatedBy: "\n")
            for (i, part) in parts.enumerated() {
                if !part.isEmpty { w.webView.evaluateJavaScript(WebScripts.insert(part)) }
                if i < parts.count - 1 { w.webView.evaluateJavaScript(WebScripts.enter) }
            }
        case .note(let id):
            guard let i = widgets.firstIndex(where: { $0.id == id }) else { return }
            widgets[i].text += text
        }
    }

    func deleteBackward() {
        switch keyboardTarget {
        case .idle:
            break
        case .address(let id):
            guard let w = window(id) else { return }
            if w.addressReplaceOnType {
                w.addressText = ""
                w.addressReplaceOnType = false
            } else if !w.addressText.isEmpty {
                w.addressText.removeLast()
            }
        case .web(let id):
            window(id)?.webView.evaluateJavaScript(WebScripts.deleteBackward)
        case .note(let id):
            guard let i = widgets.firstIndex(where: { $0.id == id }), !widgets[i].text.isEmpty else { return }
            widgets[i].text.removeLast()
        }
    }

    // MARK: - Mouse

    private func clamped(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(max(0, p.x), screenSize.width - 2),
                y: min(max(0, p.y), screenSize.height - 2))
    }

    func moveCursor(by delta: CGSize) {
        let p = pointer.position
        pointer.position = clamped(CGPoint(x: p.x + delta.width * cursorSpeed, y: p.y + delta.height * cursorSpeed))
        continueDrag()
    }

    func click() {
        pointer.flash()
        handleClick(at: pointer.position)
    }

    private func handleClick(at p: CGPoint) {
        // Launchpad aberto
        if launchpadOpen {
            for placed in launchpadPlaced() where placed.rect.insetBy(dx: 20, dy: 10).contains(p) {
                animate { launchpadOpen = false }
                open(placed.item)
                return
            }
            animate { launchpadOpen = false }
            return
        }

        // Menu do sistema aberto
        if systemMenuOpen {
            for placed in systemMenuEntries() where !placed.item.isSeparator && placed.rect.contains(p) {
                systemMenuOpen = false
                perform(placed.item.id)
                return
            }
            systemMenuOpen = false
            return
        }

        // Barra de menus
        if menuBarFrame.contains(p) {
            if logoFrame.contains(p) {
                setTarget(.idle)
                systemMenuOpen = true
            }
            return
        }

        // Dock
        for placed in dockPlaced() where placed.rect.insetBy(dx: -M.dockSpacing / 2, dy: -M.dockPad).contains(p) {
            dockTapped(placed.item)
            return
        }
        if dockFrame.contains(p) { return }

        // Janelas (da frente para trás)
        for w in frontToBack where !w.isMinimized && w.frame.contains(p) {
            focus(w)
            handleWindowClick(w, at: p)
            return
        }

        // Widgets
        if let widget = widgets.last(where: { widgetFrame($0).contains(p) }) {
            setTarget(widget.kind == .notes ? .note(widget.id) : .idle)
            return
        }

        setTarget(.idle)
    }

    private func dockTapped(_ item: DockItem) {
        switch item {
        case .separator:
            break
        case .launchpad:
            toggleLaunchpad()
        case .app(let id):
            guard let a = app(id) else { return }
            if let w = frontToBack.first(where: { $0.app.id == id }) {
                focus(w)
            } else {
                open(a)
            }
        }
    }

    private func handleWindowClick(_ w: WindowModel, at p: CGPoint) {
        let f = w.frame
        if WinGeo.light(f, 0).contains(p) { close(w); return }
        if WinGeo.light(f, 1).contains(p) { minimize(w); return }
        if WinGeo.light(f, 2).contains(p) { toggleMaximize(w); return }
        if WinGeo.back(f).contains(p) {
            setTarget(.idle)
            if w.webView.canGoBack { w.webView.goBack() }
            return
        }
        if WinGeo.forward(f).contains(p) {
            setTarget(.idle)
            if w.webView.canGoForward { w.webView.goForward() }
            return
        }
        if WinGeo.reload(f).contains(p) {
            setTarget(.idle)
            if w.webView.isLoading { w.webView.stopLoading() } else { w.webView.reload() }
            return
        }
        if WinGeo.address(f).contains(p) { beginAddressEdit(w); return }

        let c = WinGeo.content(f)
        guard c.contains(p) else { return }
        let local = CGPoint(x: p.x - c.minX, y: p.y - c.minY)
        let id = w.id
        w.webView.evaluateJavaScript(WebScripts.click(at: local)) { [weak self] result, _ in
            guard let self = self else { return }
            if (result as? String) == "edit" {
                self.setTarget(.web(id))
            } else if self.keyboardTarget != .idle {
                self.setTarget(.idle)
            }
        }
    }

    func scroll(by delta: CGSize) {
        let p = pointer.position
        guard !launchpadOpen, workArea.contains(p) || frontWindow?.frame.contains(p) == true else { return }
        guard let w = frontToBack.first(where: { !$0.isMinimized && $0.frame.contains(p) }) else { return }
        let c = WinGeo.content(w.frame)
        guard c.contains(p) else { return }
        let local = CGPoint(x: p.x - c.minX, y: p.y - c.minY)
        w.webView.evaluateJavaScript(WebScripts.scroll(at: local, dx: delta.width, dy: delta.height))
    }

    // Segurar e arrastar: mover janela/widget ou redimensionar janela pelo canto.
    func pressBegan() {
        pointer.pressed = true
        let p = pointer.position
        guard !launchpadOpen, !systemMenuOpen, !menuBarFrame.contains(p), !dockFrame.contains(p) else { return }

        if let w = frontToBack.first(where: { !$0.isMinimized && $0.frame.contains(p) }) {
            focus(w)
            let f = w.frame
            if !w.isMaximized && WinGeo.resize(f).contains(p) {
                drag = .resize(w)
                return
            }
            let onControl = WinGeo.lights(f).contains(p) || WinGeo.back(f).contains(p)
                || WinGeo.forward(f).contains(p) || WinGeo.address(f).contains(p)
            if WinGeo.title(f).contains(p) && !onControl {
                if w.isMaximized {
                    let r = w.restoreFrame
                    w.isMaximized = false
                    w.frame = CGRect(x: p.x - r.width / 2, y: max(M.menuBar, p.y - M.titleBar / 2),
                                     width: r.width, height: r.height)
                }
                drag = .move(w, CGSize(width: p.x - w.frame.minX, height: p.y - w.frame.minY))
            }
            return
        }

        if let widget = widgets.last(where: { widgetFrame($0).contains(p) }) {
            drag = .widget(widget.id, CGSize(width: p.x - widget.origin.x, height: p.y - widget.origin.y))
        }
    }

    private func continueDrag() {
        let p = pointer.position
        let area = workArea
        switch drag {
        case .none:
            break
        case .move(let w, let grab):
            var f = w.frame
            f.origin.x = p.x - grab.width
            f.origin.y = min(max(area.minY, p.y - grab.height), area.maxY - 40)
            w.frame = f
        case .resize(let w):
            var f = w.frame
            f.size.width = max(M.minWindow.width, p.x - f.minX)
            f.size.height = max(M.minWindow.height, min(p.y, area.maxY) - f.minY)
            w.frame = f
        case .widget(let id, let grab):
            guard let i = widgets.firstIndex(where: { $0.id == id }) else { return }
            let size = widgets[i].kind.size
            widgets[i].origin = CGPoint(x: min(max(area.minX, p.x - grab.width), area.maxX - size.width),
                                        y: min(max(area.minY, p.y - grab.height), area.maxY - size.height))
        }
    }

    func pressEnded() {
        pointer.pressed = false
        // Soltar a janela encostada na barra de menus = ampliar.
        if case .move(let w, _) = drag, pointer.position.y <= M.menuBar + 2 {
            maximize(w)
        }
        drag = .none
    }
}
