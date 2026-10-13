import SwiftUI
import Combine
import WebKit
import UIKit
import LocalAuthentication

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

/// Formato do cursor (seta ou setas de redimensionar).
enum CursorShape { case arrow, resizeH, resizeV, resizeNWSE, resizeNESW }

/// Bordas usadas ao redimensionar uma janela.
struct ResizeEdges: Equatable {
    var left = false, right = false, top = false, bottom = false
    var any: Bool { left || right || top || bottom }
    var shape: CursorShape {
        if (left && top) || (right && bottom) { return .resizeNWSE }
        if (right && top) || (left && bottom) { return .resizeNESW }
        if left || right { return .resizeH }
        if top || bottom { return .resizeV }
        return .arrow
    }
}

/// Encaixe de janelas (arrastar até as bordas da tela).
enum SnapZone { case left, right, topLeft, topRight, bottomLeft, bottomRight, full }

enum PanelKind { case control, notifications }
enum ControlSlider { case brightness, volume }

/// Medidas da Central de Controle (coordenadas internas do painel).
enum ControlGeo {
    static let size = CGSize(width: 340, height: 452)
    static let connectivity = CGRect(x: 14, y: 14, width: 156, height: 150)
    static let dnd = CGRect(x: 178, y: 14, width: 148, height: 71)
    static let appearance = CGRect(x: 178, y: 93, width: 148, height: 71)
    static let brightnessBlock = CGRect(x: 14, y: 176, width: 312, height: 60)
    static let volumeBlock = CGRect(x: 14, y: 246, width: 312, height: 60)
    static func track(_ block: CGRect) -> CGRect { CGRect(x: block.minX + 14, y: block.minY + 32, width: block.width - 28, height: 18) }
    static let mediaBlock = CGRect(x: 14, y: 316, width: 312, height: 64)
    static func mediaButton(_ i: Int) -> CGRect { CGRect(x: 14 + 312 - 118 + CGFloat(i) * 38, y: 316 + 16, width: 32, height: 32) }
    static func bottomButton(_ i: Int) -> CGRect {
        let w: CGFloat = (312 - 18) / 4
        return CGRect(x: 14 + CGFloat(i) * (w + 6), y: 392, width: w, height: 46)
    }
}

/// Medidas da Central de Notificações (coordenadas internas do painel).
enum NotifGeo {
    static let width: CGFloat = 370
    static let header: CGFloat = 52
    static let row: CGFloat = 62
    static let gap: CGFloat = 8
    static func clearButton(_ w: CGFloat) -> CGRect { CGRect(x: w - 110, y: 13, width: 96, height: 26) }
    static func rowRect(_ i: Int, _ w: CGFloat) -> CGRect {
        CGRect(x: 12, y: header + CGFloat(i) * (row + gap), width: w - 24, height: row)
    }
}

/// Cursor separado do resto do estado para não redesenhar a tela toda a cada movimento.
final class PointerModel: ObservableObject {
    @Published var position = CGPoint(x: 960, y: 540)
    @Published var pressed = false
    @Published var shape: CursorShape = .arrow

    func flash() {
        pressed = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.pressed = false
        }
    }
}

/// Desenho por cima da tela.
final class DrawModel: ObservableObject {
    struct Stroke {
        var points: [CGPoint]
        var color: UInt32
        var width: CGFloat
    }

    @Published var strokes: [Stroke] = []
    @Published var active = false
    @Published var color: UInt32 = 0xFF453A
    @Published var width: CGFloat = 5
    private var drawing = false

    static let colors: [UInt32] = [0xFF453A, 0xFFD60A, 0x30D158, 0x0A84FF, 0xBF5AF2, 0xFFFFFF, 0x111111]

    func begin(at p: CGPoint) {
        strokes.append(Stroke(points: [p], color: color, width: width))
        drawing = true
    }

    func add(_ p: CGPoint) {
        guard drawing, !strokes.isEmpty else { return }
        strokes[strokes.count - 1].points.append(p)
    }

    func end() { drawing = false }

    func undo() {
        if !strokes.isEmpty { strokes.removeLast() }
    }

    func clear() { strokes = [] }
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
    static let tabBar: CGFloat = 34
    static let resize: CGFloat = 20
    static let minWindow = CGSize(width: 300, height: 320)

    static let dockIcon: CGFloat = 56
    static let dockPad: CGFloat = 9
    static let dockSpacing: CGFloat = 10
    static let dockGap: CGFloat = 8
    static var dockHeight: CGFloat { dockIcon + dockPad * 2 + 4 }
    static var dockReserve: CGFloat { dockHeight + dockGap + 6 }

    static let menuWidth: CGFloat = 290
    static let menuItem: CGFloat = 28
    static let menuSeparator: CGFloat = 11

    static let launchColumns = 8
    static let launchCell = CGSize(width: 140, height: 124)
    static let launchIcon: CGFloat = 76

    static let spaceCount = 4
}

/// Áreas de uma janela estilo macOS.
enum WinGeo {
    static func chrome(_ tabs: Bool) -> CGFloat { M.titleBar + (tabs ? M.tabBar : 0) }

    static func title(_ f: CGRect) -> CGRect {
        CGRect(x: f.minX, y: f.minY, width: f.width, height: M.titleBar)
    }
    /// 0 = fechar (vermelho), 1 = minimizar (amarelo), 2 = tela cheia (verde)
    static func light(_ f: CGRect, _ i: Int) -> CGRect {
        CGRect(x: f.minX + 12 + CGFloat(i) * 20, y: f.minY + (M.titleBar - 20) / 2, width: 20, height: 20)
    }
    static func lights(_ f: CGRect) -> CGRect {
        CGRect(x: f.minX + 12, y: f.minY + (M.titleBar - 20) / 2, width: 60, height: 20)
    }
    static func back(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 86, y: f.minY + 12, width: 28, height: 28) }
    static func forward(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 118, y: f.minY + 12, width: 28, height: 28) }
    static func address(_ f: CGRect, newTab: Bool = false) -> CGRect {
        let left = f.minX + 158
        let right = f.maxX - (newTab ? 52 : 16)
        let available = max(60, right - left)
        let width = min(620, available)
        let x = f.width > 760 ? min(max(left, f.midX - width / 2), right - width) : left
        return CGRect(x: x, y: f.minY + 11, width: width, height: 30)
    }
    static func reload(_ f: CGRect, newTab: Bool = false) -> CGRect {
        let a = address(f, newTab: newTab)
        return CGRect(x: a.maxX - 30, y: a.minY + 1, width: 28, height: 28)
    }
    static func newTabButton(_ f: CGRect) -> CGRect {
        CGRect(x: f.maxX - 44, y: f.minY + 12, width: 28, height: 28)
    }
    static func tabBar(_ f: CGRect) -> CGRect {
        CGRect(x: f.minX, y: f.minY + M.titleBar, width: f.width, height: M.tabBar)
    }
    static func tab(_ f: CGRect, _ i: Int, _ count: Int) -> CGRect {
        let available = f.width - 16
        let w = min(240, available / CGFloat(max(1, count)))
        return CGRect(x: f.minX + 8 + CGFloat(i) * w, y: f.minY + M.titleBar + 4, width: w - 4, height: M.tabBar - 8)
    }
    static func tabClose(_ tab: CGRect) -> CGRect {
        CGRect(x: tab.maxX - 24, y: tab.midY - 9, width: 18, height: 18)
    }
    static func content(_ f: CGRect, tabs: Bool = false) -> CGRect {
        let c = chrome(tabs)
        return CGRect(x: f.minX, y: f.minY + c, width: f.width, height: max(0, f.height - c))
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

/// Item de menu (barra de menus ou clique direito).
struct MenuAction {
    var title: String
    var symbol: String = ""
    var enabled: Bool = true
    var checked: Bool = false
    var isSeparator: Bool = false
    var action: (() -> Void)? = nil

    static var separator: MenuAction { MenuAction(title: "", isSeparator: true) }
}

struct PopupMenu {
    var origin: CGPoint
    var items: [MenuAction]
    /// "menubar:<id>" para menus da barra; "context" para clique direito.
    var source: String
}

struct MenuTitle {
    let id: String
    let title: String
    let bold: Bool
}

enum WindowLayout {
    case phone        // em pé, versão celular
    case full         // ocupa a área útil
    case fullScreen   // tela inteira, sem barra de menus e Dock
}

/// Arquivo de backup: sessão + foto do papel de parede.
struct BackupFile: Codable {
    var session: SessionSnapshot
    var wallpaperJPEG: Data?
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
    @Published var popup: PopupMenu?
    @Published var helpOpen = false
    @Published var toast: String?
    @Published var locked = false
    @Published var currentSpace = 0
    /// Central de Controle ou de Notificações aberta.
    @Published var panel: PanelKind?
    @Published var notifications: [DeskNotification] = []
    @Published var doNotDisturb = false
    @Published var brightnessLevel: CGFloat = 0.5
    /// Prévia do encaixe enquanto arrasta uma janela até a borda.
    @Published var snapPreview: CGRect?
    /// Arquivos e pastas da pasta Mesa (aparecem na área de trabalho).
    @Published var desktopFiles: [URL] = []
    @Published var selectedDesktopFile: URL?

    // Personalização (salva)
    @Published var wallpaper: WallpaperChoice = .preset("aurora")
    @Published var wallpaperImage: UIImage?
    @Published var widgets: [WidgetItem] = []
    @Published var pinnedAppIDs: [String] = AppCatalog.defaultDock
    @Published var customApps: [CustomAppData] = []
    @Published var cursorSpeed: Double = 1.0
    @Published var weatherCity = "São Paulo"
    @Published var lockEnabled = false
    @Published var themeID = "escuro"
    @Published var accentHex: UInt32 = 0x0A84FF
    @Published var fontChoice = "system"

    /// Pede ao iPhone para abrir a tela de Ajustes.
    let openPhoneSettings = PassthroughSubject<Void, Never>()
    /// Pede ao iPhone para escolher arquivos (destino = pasta relativa).
    let requestImport = PassthroughSubject<String, Never>()
    /// Pede ao iPhone para compartilhar arquivos.
    let requestShare = PassthroughSubject<[URL], Never>()

    let pointer = PointerModel()
    let draw = DrawModel()

    /// Dock visível enquanto uma janela está em tela cheia (cursor levado à borda de baixo).
    private(set) var dockRevealed = false

    private enum DragMode {
        case none
        case move(WindowModel, CGSize)
        case resize(WindowModel, ResizeEdges, CGRect, CGPoint)
        case widget(UUID, CGSize)
        case slider(ControlSlider)
    }
    private var lastTitleClick: (id: UUID, time: Date)?
    private var drag: DragMode = .none
    private var saveTimer: Timer?
    private var lastSaved: Data?
    private var toastWork: DispatchWorkItem?
    private var backgroundDate: Date?
    private var leftForOtherApp = false

    var theme: ThemeStyle { Themes.get(themeID) }
    var accent: Color { Color(hex: accentHex) }

    private init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        FileService.ensureFolders()
        FontStore.registerAll()
        if let s = SessionStore.load() {
            apply(s)
        } else {
            widgets = DesktopState.defaultWidgets()
        }
        locked = lockEnabled
        refreshDesktopFiles()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.saveSession()
            self?.refreshDesktopFiles()
        }
    }

    var apps: [DeskApp] {
        AppCatalog.builtIn + AppCatalog.iphoneApps + customApps.compactMap { AppCatalog.make(from: $0) }
    }
    var visibleApps: [DeskApp] { apps.filter { !$0.hidden } }
    func app(_ id: String) -> DeskApp? { apps.first(where: { $0.id == id }) }

    private func animate(_ changes: () -> Void) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { changes() }
    }

    /// Aviso rápido no topo da tela. Com `log`, também fica guardado na Central de Notificações.
    func showToast(_ message: String, log: Bool = true) {
        if log {
            notifications.insert(DeskNotification(text: message, date: Date()), at: 0)
            if notifications.count > 60 { notifications.removeLast(notifications.count - 60) }
            if doNotDisturb { return }
        }
        toastWork?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { toast = message }
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeIn(duration: 0.3)) { self?.toast = nil }
        }
        toastWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: work)
    }

    // MARK: - Sessão (salvar, retomar, backup)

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

    private func apply(_ s: SessionSnapshot) {
        wallpaper = s.wallpaper
        wallpaperImage = nil
        if case .photo = s.wallpaper {
            wallpaperImage = UIImage(contentsOfFile: SessionStore.wallpaperURL.path)
            if wallpaperImage == nil { wallpaper = .preset("aurora") }
        }
        widgets = s.widgets
        pinnedAppIDs = s.pinned
        customApps = s.customApps
        cursorSpeed = s.cursorSpeed
        weatherCity = s.weatherCity
        lockEnabled = s.lockEnabled
        themeID = s.theme
        accentHex = s.accentHex
        fontChoice = s.fontChoice
        currentSpace = min(max(0, s.currentSpace), M.spaceCount - 1)

        for snap in s.windows {
            guard let found = self.app(snap.appID), found.kind.opensInWindow else { continue }
            let url = snap.url.flatMap { WindowModel.resolve($0) }
            let w = WindowModel(app: found, frame: snap.frame, maximized: snap.maximized, url: url, desktop: snap.desktopMode)
            w.restoreFrame = snap.restoreFrame
            w.isMinimized = snap.minimized
            w.space = min(max(0, snap.space), M.spaceCount - 1)
            if snap.tabs.count > 1 {
                w.restoreTabs(snap.tabs.compactMap { WindowModel.resolve($0) }, selected: snap.selectedTab)
            }
            if snap.fullScreen {
                w.isFullScreen = true
                w.preFullScreenFrame = snap.restoreFrame
                w.preFullScreenMaximized = snap.maximized
            }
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
        s.lockEnabled = lockEnabled
        s.theme = themeID
        s.accentHex = accentHex
        s.fontChoice = fontChoice
        s.currentSpace = currentSpace
        s.windows = zOrder.compactMap { window($0) }.map { w in
            WindowSnapshot(appID: w.app.id, url: w.currentURLString,
                           frame: w.isFullScreen ? w.preFullScreenFrame : w.frame,
                           restoreFrame: w.isFullScreen ? w.preFullScreenFrame : w.restoreFrame,
                           maximized: w.isFullScreen ? w.preFullScreenMaximized : w.isMaximized,
                           minimized: w.isMinimized, fullScreen: w.isFullScreen, desktopMode: w.desktopMode,
                           space: w.space, tabs: w.tabs.count > 1 ? w.tabURLStrings : [], selectedTab: w.selectedTab)
        }
        return s
    }

    func saveSession() {
        guard let data = try? JSONEncoder().encode(makeSnapshot()), data != lastSaved else { return }
        lastSaved = data
        try? data.write(to: SessionStore.sessionURL, options: .atomic)
    }

    /// Gera o arquivo de backup para compartilhar/salvar.
    func exportBackup() -> URL? {
        saveSession()
        var photo: Data?
        if case .photo = wallpaper { photo = try? Data(contentsOf: SessionStore.wallpaperURL) }
        let file = BackupFile(session: makeSnapshot(), wallpaperJPEG: photo)
        guard let data = try? JSONEncoder().encode(file) else { return nil }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd-HHmm"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("WFDesk-backup-\(f.string(from: Date())).json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// Restaura um backup (substitui a sessão atual).
    @discardableResult
    func importBackup(_ data: Data) -> Bool {
        let decoder = JSONDecoder()
        let session: SessionSnapshot
        if let file = try? decoder.decode(BackupFile.self, from: data) {
            if let jpeg = file.wallpaperJPEG {
                try? jpeg.write(to: SessionStore.wallpaperURL, options: .atomic)
            }
            session = file.session
        } else if let plain = try? decoder.decode(SessionSnapshot.self, from: data) {
            session = plain
        } else {
            return false
        }
        closeAll()
        apply(session)
        lastSaved = nil
        saveSession()
        updateScreen(screenSize)
        showToast("Backup restaurado")
        return true
    }

    // MARK: - Bloqueio

    func appDidEnterBackground() {
        backgroundDate = Date()
        saveSession()
    }

    func appWillEnterForeground() {
        defer { leftForOtherApp = false }
        guard lockEnabled, let since = backgroundDate else { return }
        let away = Date().timeIntervalSince(since)
        // Voltar rápido de um app do iPhone aberto pelo WF Desk não pede desbloqueio.
        if away > (leftForOtherApp ? 300 : 10) { locked = true }
    }

    func lockNow() {
        popup = nil
        setTarget(.idle)
        locked = true
    }

    func unlock() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            locked = false
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Desbloquear o WF Desk") { success, _ in
            DispatchQueue.main.async {
                if success { self.locked = false }
            }
        }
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

    func installFont(from url: URL) -> Bool {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let name = FontStore.install(from: url) else { return false }
        fontChoice = "custom:" + name
        return true
    }

    func addWidget(_ kind: WidgetKind, at point: CGPoint? = nil) {
        let size = kind.size
        let area = workArea
        let p = point ?? CGPoint(x: area.midX - size.width / 2, y: area.minY + 40)
        let origin = CGPoint(x: min(max(area.minX, p.x), area.maxX - size.width),
                             y: min(max(area.minY, p.y), area.maxY - size.height))
        animate { widgets.append(WidgetItem(kind: kind, origin: origin)) }
    }

    func removeWidget(_ id: UUID) {
        if keyboardTarget == .note(id) { setTarget(.idle) }
        animate { widgets.removeAll { $0.id == id } }
    }

    /// Organiza os widgets em colunas a partir do canto superior esquerdo.
    func arrangeWidgets() {
        let area = workArea
        var x: CGFloat = 24
        var y: CGFloat = area.minY + 24
        var columnWidth: CGFloat = 0
        var arranged = widgets
        for i in arranged.indices {
            let size = arranged[i].kind.size
            if y + size.height > area.maxY - 10 {
                x += columnWidth + 16
                y = area.minY + 24
                columnWidth = 0
            }
            arranged[i].origin = CGPoint(x: x, y: y)
            y += size.height + 16
            columnWidth = max(columnWidth, size.width)
        }
        animate { widgets = arranged }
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

    func addIPhoneApp(name: String, scheme: String, iconSite: String) {
        let s = scheme.trimmingCharacters(in: .whitespacesAndNewlines)
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty, !n.isEmpty else { return }
        let custom = CustomAppData(id: "custom-" + UUID().uuidString, name: n, url: s, vertical: true,
                                   kind: "native", iconSite: iconSite.trimmingCharacters(in: .whitespaces))
        customApps.append(custom)
        pinnedAppIDs.append(custom.id)
    }

    func addShortcut(named shortcutName: String, label: String) {
        let s = shortcutName.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return }
        let l = label.trimmingCharacters(in: .whitespaces)
        let custom = CustomAppData(id: "custom-" + UUID().uuidString, name: l.isEmpty ? s : l, url: s,
                                   vertical: true, kind: "shortcut")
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
        themeID = "escuro"
        accentHex = 0x0A84FF
        fontChoice = "system"
    }

    // MARK: - Geometria

    var workArea: CGRect {
        CGRect(x: 0, y: M.menuBar, width: screenSize.width,
               height: max(200, screenSize.height - M.menuBar - M.dockReserve))
    }
    func fullScreenFrame(for w: WindowModel) -> CGRect {
        let c = WinGeo.chrome(w.showsTabBar)
        return CGRect(x: 0, y: -c, width: screenSize.width, height: screenSize.height + c)
    }
    var menuBarFrame: CGRect { CGRect(x: 0, y: 0, width: screenSize.width, height: M.menuBar) }

    func contentRect(_ w: WindowModel) -> CGRect { WinGeo.content(w.frame, tabs: w.showsTabBar) }
    func addressRect(_ w: WindowModel) -> CGRect { WinGeo.address(w.frame, newTab: w.supportsTabs) }
    func reloadRect(_ w: WindowModel) -> CGRect { WinGeo.reload(w.frame, newTab: w.supportsTabs) }

    /// Uma janela em tela cheia esconde a barra de menus e o Dock.
    var chromeHidden: Bool { frontWindow?.isFullScreen == true && !launchpadOpen }

    func menuBarVisible(_ p: CGPoint) -> Bool {
        !chromeHidden || p.y <= M.menuBar || (popup?.source.hasPrefix("menubar") ?? false)
    }
    var dockVisible: Bool { !chromeHidden || dockRevealed }

    var menuTitles: [MenuTitle] {
        [
            MenuTitle(id: "wf", title: "WF", bold: true),
            MenuTitle(id: "app", title: frontWindow?.app.name ?? "WF Desk", bold: true),
            MenuTitle(id: "arquivo", title: "Arquivo", bold: false),
            MenuTitle(id: "editar", title: "Editar", bold: false),
            MenuTitle(id: "visualizar", title: "Visualizar", bold: false),
            MenuTitle(id: "janela", title: "Janela", bold: false),
            MenuTitle(id: "ajuda", title: "Ajuda", bold: false),
        ]
    }

    func menuBarPlaced() -> [Placed<MenuTitle>] {
        var x: CGFloat = 6
        var out: [Placed<MenuTitle>] = []
        for (i, t) in menuTitles.enumerated() {
            let width: CGFloat = t.id == "wf" ? 44 : CGFloat(t.title.count) * (t.bold ? 8.6 : 7.8) + 20
            out.append(Placed(id: i, item: t, rect: CGRect(x: x, y: 3, width: width, height: M.menuBar - 6)))
            x += width + 2
        }
        return out
    }

    /// Indicador das mesas (Spaces) na barra de menus.
    // Lado direito da barra de menus: bateria, rede, Central de Controle e relógio.
    var clockFrame: CGRect { CGRect(x: screenSize.width - 8 - 200, y: 3, width: 200, height: M.menuBar - 6) }
    var controlButtonFrame: CGRect { CGRect(x: clockFrame.minX - 6 - 32, y: 3, width: 32, height: M.menuBar - 6) }
    var networkIconFrame: CGRect { CGRect(x: controlButtonFrame.minX - 4 - 30, y: 3, width: 30, height: M.menuBar - 6) }
    var batteryFrame: CGRect { CGRect(x: networkIconFrame.minX - 6 - 72, y: 3, width: 72, height: M.menuBar - 6) }

    var controlPanelFrame: CGRect {
        CGRect(x: screenSize.width - 10 - ControlGeo.size.width, y: M.menuBar + 6,
               width: ControlGeo.size.width, height: ControlGeo.size.height)
    }
    var notificationPanelFrame: CGRect {
        CGRect(x: screenSize.width - 10 - NotifGeo.width, y: M.menuBar + 6,
               width: NotifGeo.width, height: max(200, min(640, screenSize.height - M.menuBar - 30)))
    }
    func panelFrame(_ kind: PanelKind) -> CGRect { kind == .control ? controlPanelFrame : notificationPanelFrame }

    func spacesPlaced() -> [Placed<Int>] {
        let startX = batteryFrame.minX - 14 - CGFloat(M.spaceCount) * 28
        return (0..<M.spaceCount).map { i in
            Placed(id: i, item: i, rect: CGRect(x: startX + CGFloat(i) * 28, y: 6, width: 24, height: M.menuBar - 12))
        }
    }

    func popupFrame(_ m: PopupMenu) -> CGRect {
        let h = m.items.reduce(CGFloat(12)) { $0 + ($1.isSeparator ? M.menuSeparator : M.menuItem) }
        var x = m.origin.x
        var y = m.origin.y
        if x + M.menuWidth > screenSize.width - 6 { x = screenSize.width - 6 - M.menuWidth }
        if y + h > screenSize.height - 6 { y = max(M.menuBar + 2, m.origin.y - h) }
        return CGRect(x: max(6, x), y: y, width: M.menuWidth, height: h)
    }

    func popupEntries(_ m: PopupMenu) -> [Placed<MenuAction>] {
        let frame = popupFrame(m)
        var y = frame.minY + 6
        var out: [Placed<MenuAction>] = []
        for (i, item) in m.items.enumerated() {
            let h = item.isSeparator ? M.menuSeparator : M.menuItem
            out.append(Placed(id: i, item: item, rect: CGRect(x: frame.minX + 6, y: y, width: frame.width - 12, height: h)))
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

    private func dockHit(_ p: CGPoint) -> Placed<DockItem>? {
        dockPlaced().first(where: {
            $0.item != .separator && $0.rect.insetBy(dx: -M.dockSpacing / 2, dy: -M.dockPad).contains(p)
        })
    }

    /// Launchpad organizado por seções.
    func launchpadSections() -> [(title: String, y: CGFloat)] {
        launchpadLayout().sections
    }

    func launchpadPlaced() -> [Placed<DeskApp>] {
        launchpadLayout().items
    }

    private func launchpadLayout() -> (items: [Placed<DeskApp>], sections: [(title: String, y: CGFloat)]) {
        let list = visibleApps
        let groups: [(AppCategory, [DeskApp])] = [AppCategory.tools, .web, .iphone, .shortcuts].map { cat in
            (cat, list.filter { $0.category == cat })
        }.filter { !$0.1.isEmpty }
        let cols = M.launchColumns
        let gridW = CGFloat(cols) * M.launchCell.width
        let ox = (screenSize.width - gridW) / 2
        var y: CGFloat = M.menuBar + 24
        var items: [Placed<DeskApp>] = []
        var sections: [(title: String, y: CGFloat)] = []
        var index = 0
        for (cat, apps) in groups {
            sections.append((title: cat.rawValue, y: y))
            y += 28
            for (i, a) in apps.enumerated() {
                let rect = CGRect(x: ox + CGFloat(i % cols) * M.launchCell.width,
                                  y: y + CGFloat(i / cols) * M.launchCell.height,
                                  width: M.launchCell.width, height: M.launchCell.height)
                items.append(Placed(id: index, item: a, rect: rect))
                index += 1
            }
            y += CGFloat((apps.count + cols - 1) / cols) * M.launchCell.height + 6
        }
        return (items, sections)
    }

    func widgetFrame(_ w: WidgetItem) -> CGRect { CGRect(origin: w.origin, size: w.kind.size) }

    // MARK: - Ícones da Mesa

    static let desktopIcon = CGSize(width: 96, height: 92)

    var mesaFolder: URL { FileService.root.appendingPathComponent("Mesa", isDirectory: true) }

    func refreshDesktopFiles() {
        let items = (try? FileManager.default.contentsOfDirectory(
            at: mesaFolder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
        let sorted = items.sorted {
            let d0 = FileService.isDirectory($0), d1 = FileService.isDirectory($1)
            if d0 != d1 { return d0 }
            return $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
        if sorted != desktopFiles { desktopFiles = sorted }
    }

    /// Ícones em colunas a partir do canto superior direito, como no Mac.
    func desktopIconsPlaced() -> [Placed<URL>] {
        let area = workArea
        let size = DesktopState.desktopIcon
        let rows = max(1, Int((area.height - 20) / size.height))
        return desktopFiles.enumerated().map { i, url in
            let col = i / rows
            let row = i % rows
            return Placed(id: i, item: url, rect: CGRect(x: area.maxX - 16 - size.width * CGFloat(col + 1),
                                                         y: area.minY + 14 + size.height * CGFloat(row),
                                                         width: size.width, height: size.height))
        }
    }

    private var lastIconClick: (url: URL, time: Date)?

    private func desktopIconAt(_ p: CGPoint) -> URL? {
        desktopIconsPlaced().first(where: { $0.rect.contains(p) })?.item
    }

    private func desktopIconClicked(_ url: URL) {
        setTarget(.idle)
        if let last = lastIconClick, last.url == url, Date().timeIntervalSince(last.time) < 0.5 {
            lastIconClick = nil
            openDesktopItem(url)
            return
        }
        lastIconClick = (url, Date())
        selectedDesktopFile = url
    }

    func openDesktopItem(_ url: URL) {
        selectedDesktopFile = nil
        if FileService.isDirectory(url) {
            guard let files = app("arquivos") else { return }
            var c = URLComponents(string: "https://wfdesk.local/arquivos")!
            c.queryItems = [URLQueryItem(name: "dir", value: FileService.relative(url))]
            open(files, url: c.url)
        } else {
            openFile(url)
        }
    }

    private func desktopIconMenuItems(_ url: URL) -> [MenuAction] {
        let rel = FileService.relative(url)
        return [
            MenuAction(title: "Abrir", symbol: "arrow.up.forward.app", action: { self.openDesktopItem(url) }),
            MenuAction(title: "Mostrar no Gestor de Arquivos", symbol: "folder", action: {
                guard let files = self.app("arquivos") else { return }
                var c = URLComponents(string: "https://wfdesk.local/arquivos")!
                c.queryItems = [URLQueryItem(name: "dir", value: "Mesa")]
                self.open(files, url: c.url)
            }),
            MenuAction(title: "Compartilhar…", symbol: "square.and.arrow.up", action: {
                self.requestShare.send([url])
            }),
            .separator,
            MenuAction(title: "Mover para a Lixeira", symbol: "trash", action: {
                try? FileService.moveToTrash([rel])
                self.selectedDesktopFile = nil
                self.refreshDesktopFiles()
                self.refreshFileManagers()
            }),
        ]
    }

    func newDesktopFolder() {
        _ = try? FileService.makeFolder(in: "Mesa", name: "Nova Pasta")
        refreshDesktopFiles()
        refreshFileManagers()
    }

    func updateScreen(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        if size != screenSize { screenSize = size }
        let area = workArea
        for w in windows {
            if w.isFullScreen {
                w.frame = fullScreenFrame(for: w)
            } else if w.isMaximized {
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

    /// Janelas da mesa atual, da frente para trás.
    var frontToBack: [WindowModel] {
        zOrder.reversed().compactMap { id in windows.first(where: { $0.id == id }) }
            .filter { $0.space == currentSpace }
    }
    var frontWindow: WindowModel? { frontToBack.first(where: { !$0.isMinimized }) }
    func isFront(_ w: WindowModel) -> Bool { frontWindow?.id == w.id }
    func window(_ id: UUID) -> WindowModel? { windows.first(where: { $0.id == id }) }
    func zIndex(of w: WindowModel) -> Double { Double((zOrder.firstIndex(of: w.id) ?? 0) + 1) }
    func isRunning(_ appID: String) -> Bool { windows.contains(where: { $0.app.id == appID }) }

    private func windowAt(_ p: CGPoint) -> WindowModel? {
        frontToBack.first(where: { !$0.isMinimized && $0.frame.contains(p) })
    }

    /// Abre um item do Dock/Launchpad: janela para sites, app do iPhone, atalho.
    func launch(_ a: DeskApp, layout: WindowLayout? = nil, url: URL? = nil) {
        popup = nil
        switch a.kind {
        case .web, .page:
            open(a, url: url, layout: layout)
        case .native, .shortcut:
            saveSession()
            leftForOtherApp = true
            let isShortcut: Bool
            if case .shortcut = a.kind { isShortcut = true } else { isShortcut = false }
            showToast(isShortcut ? "Executando atalho “\(a.name)”…" : "Abrindo \(a.name) no iPhone…")
            UIApplication.shared.open(a.url, options: [:]) { [weak self] ok in
                if !ok {
                    self?.leftForOtherApp = false
                    self?.showToast("\(a.name) não está instalado neste iPhone")
                }
            }
        }
    }

    private func frame(for a: DeskApp, layout: WindowLayout) -> (CGRect, Bool) {
        let area = workArea
        let cascade = CGFloat(windows.count % 6) * 26
        switch layout {
        case .full, .fullScreen:
            return (area, true)
        case .phone:
            let h = min(900, area.height - 20)
            let w: CGFloat = 430
            return (CGRect(x: area.midX - w / 2 + cascade, y: area.minY + max(10, (area.height - h) / 2),
                           width: w, height: h), false)
        }
    }

    func open(_ a: DeskApp, url: URL? = nil, layout: WindowLayout? = nil) {
        popup = nil
        let chosen = layout ?? (a.orientation == .landscape ? .full : .phone)
        var (rect, maximized) = frame(for: a, layout: chosen)
        if layout == nil, let size = a.windowSize {
            let area = workArea
            let cascade = CGFloat(windows.count % 6) * 26
            let w = min(size.width, area.width - 40)
            let h = min(size.height + M.titleBar, area.height - 20)
            rect = CGRect(x: area.midX - w / 2 + cascade, y: area.minY + max(10, (area.height - h) / 2) + cascade / 2,
                          width: w, height: h)
            maximized = false
        }
        let model = WindowModel(app: a, frame: rect, maximized: maximized, url: url, desktop: chosen != .phone)
        model.space = currentSpace
        if maximized {
            let area = workArea
            let w = min(1320, area.width - 120)
            let h = min(820, area.height - 60)
            let cascade = CGFloat(windows.count % 6) * 26
            model.restoreFrame = CGRect(x: area.midX - w / 2 + cascade, y: area.minY + 30 + cascade, width: w, height: h)
        }
        animate {
            windows.append(model)
            zOrder.append(model.id)
        }
        setTarget(.idle)
        if chosen == .fullScreen { enterFullScreen(model) }
        if a.id == "navegador" && url == nil { beginAddressEdit(model) }
    }

    /// Abre um endereço numa nova janela do Navegador.
    func openInBrowser(_ link: String) {
        guard let url = URL(string: link), let browser = app("navegador") else { return }
        open(browser, url: url)
    }

    /// Abre um arquivo do WF Desk no app certo.
    func openFile(_ url: URL) {
        switch FileService.openKind(url) {
        case .archive:
            let rel = FileService.relative(url)
            DispatchQueue.global(qos: .userInitiated).async {
                let result = try? FileService.unzip(rel)
                DispatchQueue.main.async {
                    self.showToast(result != nil ? "Extraído em Arquivos › \(result!)" : "Não foi possível extrair")
                    self.refreshFileManagers()
                }
            }
        case .editor:
            guard let editor = app("editor") else { return }
            var c = URLComponents(string: "https://wfdesk.local/editor")!
            c.queryItems = [URLQueryItem(name: "file", value: FileService.relative(url))]
            open(editor, url: c.url)
        case .viewer:
            guard let viewer = app("viewer") else { return }
            open(viewer, url: url, layout: .full)
        }
    }

    /// Atualiza as janelas do gerenciador de arquivos (após importar, extrair...).
    func refreshFileManagers() {
        refreshDesktopFiles()
        for w in windows {
            if case .page(let id) = w.app.kind, id == "arquivos" || id == "audio" {
                w.webView.evaluateJavaScript("if(window.refresh){refresh();}")
            }
        }
    }

    func setLayout(_ w: WindowModel, _ layout: WindowLayout) {
        if w.isFullScreen && layout != .fullScreen { exitFullScreen(w) }
        switch layout {
        case .phone:
            let (rect, _) = frame(for: w.app, layout: .phone)
            animate {
                w.isMaximized = false
                w.frame = rect
            }
            w.setDesktopMode(false)
        case .full:
            maximize(w)
            if case .web = w.app.kind { w.setDesktopMode(true) }
        case .fullScreen:
            enterFullScreen(w)
        }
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
        if w.space != currentSpace { switchSpace(to: w.space) }
        if w.isMinimized { animate { w.isMinimized = false } }
        if zOrder.last != w.id {
            zOrder.removeAll { $0 == w.id }
            zOrder.append(w.id)
        }
        objectWillChange.send()
    }

    func minimize(_ w: WindowModel) {
        if w.isFullScreen { exitFullScreen(w) }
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
        if w.isFullScreen { exitFullScreen(w); return }
        if w.isMaximized {
            animate {
                w.isMaximized = false
                w.frame = w.restoreFrame
            }
        } else {
            maximize(w)
        }
    }

    func enterFullScreen(_ w: WindowModel) {
        guard !w.isFullScreen else { return }
        w.preFullScreenFrame = w.frame
        w.preFullScreenMaximized = w.isMaximized
        focus(w)
        animate {
            w.isFullScreen = true
            w.frame = fullScreenFrame(for: w)
        }
        objectWillChange.send()
        showToast("Tela cheia: leve o cursor ao topo para ver os menus", log: false)
    }

    func exitFullScreen(_ w: WindowModel) {
        guard w.isFullScreen else { return }
        animate {
            w.isFullScreen = false
            w.isMaximized = w.preFullScreenMaximized
            w.frame = w.preFullScreenMaximized ? workArea : w.preFullScreenFrame
        }
        dockRevealed = false
        objectWillChange.send()
    }

    func toggleFullScreen(_ w: WindowModel) {
        if w.isFullScreen { exitFullScreen(w) } else { enterFullScreen(w) }
    }

    func toggleLaunchpad() {
        popup = nil
        setTarget(.idle)
        animate { launchpadOpen.toggle() }
    }

    func goBackInFrontWindow() {
        guard let w = frontWindow, w.webView.canGoBack else { return }
        w.webView.goBack()
    }

    func showDesktop() {
        frontToBack.filter { !$0.isMinimized }.forEach { minimize($0) }
    }

    func bringAllToFront() {
        frontToBack.filter { $0.isMinimized }.forEach { focus($0) }
    }

    // MARK: - Abas

    func newTab(in w: WindowModel? = nil, url: URL? = nil) {
        guard let w = w ?? frontWindow else {
            if let b = app("navegador") { open(b, url: url) }
            return
        }
        guard w.supportsTabs else {
            if let b = app("navegador") { open(b, url: url) }
            return
        }
        w.newTab(url)
        if w.isFullScreen { w.frame = fullScreenFrame(for: w) }
        if url == nil { beginAddressEdit(w) }
    }

    func closeTab(_ w: WindowModel, _ i: Int) {
        if w.closeTab(i) {
            close(w)
        } else if w.isFullScreen {
            w.frame = fullScreenFrame(for: w)
        }
        if keyboardTarget.windowID == w.id { setTarget(.idle) }
    }

    func selectTab(_ w: WindowModel, _ i: Int) {
        if keyboardTarget.windowID == w.id { setTarget(.idle) }
        w.selectTab(i)
    }

    /// Fecha a aba atual (ou a janela, se só houver uma aba).
    func closeTabOrWindow() {
        guard let w = frontWindow else { return }
        if w.tabs.count > 1 { closeTab(w, w.selectedTab) } else { close(w) }
    }

    func cycleTab(_ step: Int) {
        guard let w = frontWindow, w.tabs.count > 1 else { return }
        selectTab(w, (w.selectedTab + step + w.tabs.count) % w.tabs.count)
    }

    // MARK: - Central de Controle e Notificações

    func openPanel(_ kind: PanelKind) {
        popup = nil
        setTarget(.idle)
        if kind == .control {
            BluetoothStatus.shared.start()
            brightnessLevel = PhoneBrightness.level
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) { panel = kind }
    }

    func closePanel() {
        guard panel != nil else { return }
        withAnimation(.easeOut(duration: 0.18)) { panel = nil }
    }

    func setSlider(_ kind: ControlSlider, _ value: CGFloat) {
        let v = min(1, max(0, value))
        switch kind {
        case .brightness:
            brightnessLevel = v
            PhoneBrightness.set(v)
        case .volume:
            SystemVolume.shared.set(Float(v))
        }
    }

    private func sliderValue(_ block: CGRect, at local: CGPoint) -> CGFloat {
        let t = ControlGeo.track(block)
        return (local.x - t.minX) / t.width
    }

    private func controlPanelClick(_ local: CGPoint) {
        if ControlGeo.connectivity.contains(local) {
            showToast("Wi‑Fi, Bluetooth e dados móveis se ligam pela Central de Controle do iPhone (deslize do canto superior direito).", log: false)
            return
        }
        if ControlGeo.dnd.contains(local) {
            doNotDisturb.toggle()
            return
        }
        if ControlGeo.appearance.contains(local) {
            themeID = Themes.get(themeID).light ? "escuro" : "claro"
            return
        }
        if ControlGeo.brightnessBlock.contains(local) {
            setSlider(.brightness, sliderValue(ControlGeo.brightnessBlock, at: local))
            return
        }
        if ControlGeo.volumeBlock.contains(local) {
            setSlider(.volume, sliderValue(ControlGeo.volumeBlock, at: local))
            return
        }
        let music = MusicService.shared
        if ControlGeo.mediaButton(0).contains(local) { music.previous(); return }
        if ControlGeo.mediaButton(1).contains(local) { music.togglePlay(); return }
        if ControlGeo.mediaButton(2).contains(local) { music.next(); return }
        if ControlGeo.mediaBlock.contains(local) { music.start(); return }
        for i in 0..<4 where ControlGeo.bottomButton(i).contains(local) {
            closePanel()
            switch i {
            case 0: lockNow()
            case 1: toggleDrawMode()
            case 2: showDesktop()
            default: openPhoneSettings.send()
            }
            return
        }
    }

    private func notificationPanelClick(_ local: CGPoint) {
        let w = notificationPanelFrame.width
        if NotifGeo.clearButton(w).contains(local) {
            withAnimation { notifications = [] }
        }
    }

    // MARK: - Encaixe e redimensionamento de janelas

    func snapRect(_ zone: SnapZone) -> CGRect {
        let area = workArea
        let a = area.insetBy(dx: 6, dy: 6)
        let hw = (a.width - 6) / 2
        let hh = (a.height - 6) / 2
        switch zone {
        case .full: return area
        case .left: return CGRect(x: a.minX, y: a.minY, width: hw, height: a.height)
        case .right: return CGRect(x: a.maxX - hw, y: a.minY, width: hw, height: a.height)
        case .topLeft: return CGRect(x: a.minX, y: a.minY, width: hw, height: hh)
        case .topRight: return CGRect(x: a.maxX - hw, y: a.minY, width: hw, height: hh)
        case .bottomLeft: return CGRect(x: a.minX, y: a.maxY - hh, width: hw, height: hh)
        case .bottomRight: return CGRect(x: a.maxX - hw, y: a.maxY - hh, width: hw, height: hh)
        }
    }

    /// Zona de encaixe para a posição do cursor ao arrastar uma janela.
    private func snapZone(at p: CGPoint) -> SnapZone? {
        let area = workArea
        let corner: CGFloat = 140
        if p.y <= M.menuBar + 2 {
            if p.x <= 4 { return .topLeft }
            if p.x >= screenSize.width - 6 { return .topRight }
            return .full
        }
        if p.x <= 4 {
            if p.y < area.minY + corner { return .topLeft }
            if p.y > area.maxY - corner { return .bottomLeft }
            return .left
        }
        if p.x >= screenSize.width - 6 {
            if p.y < area.minY + corner { return .topRight }
            if p.y > area.maxY - corner { return .bottomRight }
            return .right
        }
        return nil
    }

    /// Encaixa a janela numa metade ou num quarto da tela.
    func tile(_ w: WindowModel, _ zone: SnapZone) {
        if w.isFullScreen { exitFullScreen(w) }
        focus(w)
        if zone == .full {
            maximize(w)
            return
        }
        if !w.isTiled && !w.isMaximized { w.restoreFrame = w.frame }
        animate {
            w.isMaximized = false
            w.frame = snapRect(zone)
        }
        w.isTiled = true
    }

    /// Devolve a janela ao tamanho de antes e centraliza.
    func centerWindow(_ w: WindowModel) {
        if w.isFullScreen { exitFullScreen(w) }
        let area = workArea
        let r = w.restoreFrame
        let size = CGSize(width: min(r.width, area.width - 40), height: min(r.height, area.height - 20))
        animate {
            w.isMaximized = false
            w.frame = CGRect(x: area.midX - size.width / 2, y: area.minY + (area.height - size.height) / 2,
                             width: size.width, height: size.height)
        }
        w.isTiled = false
    }

    /// Bordas da janela sob o cursor (para redimensionar).
    private func resizeEdges(_ w: WindowModel, at p: CGPoint) -> ResizeEdges {
        guard !w.isFullScreen else { return ResizeEdges() }
        let f = w.frame
        let band: CGFloat = 8
        let corner: CGFloat = 20
        var e = ResizeEdges()
        e.left = p.x - f.minX <= band
        e.right = f.maxX - p.x <= band
        e.top = p.y - f.minY <= 4
        e.bottom = f.maxY - p.y <= band
        if f.maxY - p.y <= corner {
            if p.x - f.minX <= corner { e.left = true; e.bottom = true }
            if f.maxX - p.x <= corner { e.right = true; e.bottom = true }
        }
        if p.y - f.minY <= corner && (e.left || e.right) { e.top = true }
        return e
    }

    private func snapMenuItems(_ w: WindowModel?) -> [MenuAction] {
        let has = w != nil
        func item(_ title: String, _ symbol: String, _ zone: SnapZone) -> MenuAction {
            MenuAction(title: title, symbol: symbol, enabled: has, action: { if let w = w { self.tile(w, zone) } })
        }
        return [
            item("Encaixar à Esquerda", "rectangle.lefthalf.filled", .left),
            item("Encaixar à Direita", "rectangle.righthalf.filled", .right),
            item("Canto Superior Esquerdo", "rectangle.inset.topleft.filled", .topLeft),
            item("Canto Superior Direito", "rectangle.inset.topright.filled", .topRight),
            item("Canto Inferior Esquerdo", "rectangle.inset.bottomleft.filled", .bottomLeft),
            item("Canto Inferior Direito", "rectangle.inset.bottomright.filled", .bottomRight),
            MenuAction(title: "Centralizar", symbol: "rectangle.center.inset.filled", enabled: has,
                       action: { if let w = w { self.centerWindow(w) } }),
        ]
    }

    // MARK: - Mesas (Spaces)

    func switchSpace(to i: Int) {
        let target = min(max(0, i), M.spaceCount - 1)
        guard target != currentSpace else { return }
        popup = nil
        setTarget(.idle)
        withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) { currentSpace = target }
        showToast("Mesa \(target + 1)", log: false)
    }

    func moveWindow(_ w: WindowModel, toSpace i: Int) {
        w.space = min(max(0, i), M.spaceCount - 1)
        objectWillChange.send()
        switchSpace(to: w.space)
        focus(w)
    }

    // MARK: - Desenho

    func toggleDrawMode() {
        draw.active.toggle()
        popup = nil
        setTarget(.idle)
        showToast(draw.active ? "Modo desenho: deslize no iPhone para desenhar" : "Modo desenho desligado", log: false)
    }

    func strokeBegan() {
        guard draw.active else { return }
        draw.begin(at: pointer.position)
    }

    func strokeEnded() { draw.end() }

    /// Salva o desenho como imagem em Arquivos › Desenhos.
    func saveDrawing() {
        let size = screenSize
        let strokes = draw.strokes
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(red: 0x11 / 255, green: 0x11 / 255, blue: 0x14 / 255, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            for stroke in strokes {
                guard let first = stroke.points.first else { continue }
                let c = stroke.color
                let color = UIColor(red: CGFloat((c >> 16) & 0xFF) / 255, green: CGFloat((c >> 8) & 0xFF) / 255,
                                    blue: CGFloat(c & 0xFF) / 255, alpha: 1)
                if stroke.points.count == 1 {
                    color.setFill()
                    UIBezierPath(ovalIn: CGRect(x: first.x - stroke.width / 2, y: first.y - stroke.width / 2,
                                                width: stroke.width, height: stroke.width)).fill()
                    continue
                }
                let path = UIBezierPath()
                path.move(to: first)
                for p in stroke.points.dropFirst() { path.addLine(to: p) }
                path.lineWidth = stroke.width
                path.lineCapStyle = .round
                path.lineJoinStyle = .round
                color.setStroke()
                path.stroke()
            }
        }
        guard let png = image.pngData() else {
            showToast("Não foi possível salvar o desenho")
            return
        }
        FileService.ensureFolders()
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH.mm"
        let dest = FileService.uniqueURL(FileService.root.appendingPathComponent("Desenhos")
            .appendingPathComponent("Desenho \(f.string(from: Date())).png"))
        do {
            try png.write(to: dest, options: .atomic)
            showToast("Desenho salvo em Arquivos › Desenhos")
            refreshFileManagers()
        } catch {
            showToast("Não foi possível salvar o desenho")
        }
    }

    // MARK: - Menus

    private func showMenu(_ items: [MenuAction], at p: CGPoint, source: String = "context") {
        guard !items.isEmpty else { return }
        popup = PopupMenu(origin: CGPoint(x: p.x + 2, y: p.y + 2), items: items, source: source)
    }

    private func openMenuBarMenu(_ placed: Placed<MenuTitle>) {
        popup = PopupMenu(origin: CGPoint(x: placed.rect.minX, y: M.menuBar + 2),
                          items: menuBarItems(placed.item.id), source: "menubar:\(placed.item.id)")
    }

    private func menuBarItems(_ id: String) -> [MenuAction] {
        let w = frontWindow
        let has = w != nil
        switch id {
        case "wf":
            return [
                MenuAction(title: "Sobre o WF Desk", symbol: "info.circle", action: { self.helpOpen = true }),
                .separator,
                MenuAction(title: "Ajustes do Sistema…", symbol: "gearshape", action: { self.openPhoneSettings.send() }),
                MenuAction(title: "Arquivos", symbol: "folder", action: { if let a = self.app("arquivos") { self.launch(a) } }),
                .separator,
                MenuAction(title: "Launchpad", symbol: "square.grid.3x3.fill", action: { self.toggleLaunchpad() }),
                MenuAction(title: "Mostrar Área de Trabalho", symbol: "menubar.rectangle", action: { self.showDesktop() }),
                MenuAction(title: draw.active ? "Sair do Modo Desenho" : "Modo Desenho", symbol: "pencil.tip",
                           checked: draw.active, action: { self.toggleDrawMode() }),
                .separator,
                MenuAction(title: "Bloquear Tela", symbol: "lock.fill", action: { self.lockNow() }),
                MenuAction(title: "Fechar Todas as Janelas", symbol: "xmark.square", enabled: !windows.isEmpty,
                           action: { self.closeAll() }),
            ]
        case "app":
            guard let w = w else {
                return [
                    MenuAction(title: "Launchpad", symbol: "square.grid.3x3.fill", action: { self.toggleLaunchpad() }),
                    MenuAction(title: "Ajustes do Sistema…", symbol: "gearshape", action: { self.openPhoneSettings.send() }),
                ]
            }
            let a = w.app
            let mine = windows.filter { $0.app.id == a.id }
            return [
                MenuAction(title: "Nova Janela de \(a.name)", symbol: "plus.rectangle", action: { self.open(a) }),
                .separator,
                MenuAction(title: "Ocultar \(a.name)", symbol: "eye.slash", action: { mine.forEach { self.minimize($0) } }),
                MenuAction(title: "Encerrar \(a.name)", symbol: "xmark.circle", action: { mine.forEach { self.close($0) } }),
            ]
        case "arquivo":
            return [
                MenuAction(title: "Nova Aba", symbol: "plus.square.on.square", action: { self.newTab() }),
                MenuAction(title: "Nova Janela", symbol: "plus.rectangle", action: {
                    if let a = w?.app ?? self.app("navegador") { self.open(a) }
                }),
                MenuAction(title: "Nova Janela do Navegador", symbol: "globe", action: {
                    if let b = self.app("navegador") { self.open(b) }
                }),
                MenuAction(title: "Abrir Endereço…", symbol: "link", enabled: has, action: {
                    if let w = w { self.beginAddressEdit(w) }
                }),
                MenuAction(title: "Abrir Arquivos", symbol: "folder", action: {
                    if let a = self.app("arquivos") { self.launch(a) }
                }),
                .separator,
                MenuAction(title: "Fechar Aba", symbol: "xmark.square", enabled: (w?.tabs.count ?? 0) > 1, action: {
                    if let w = w { self.closeTab(w, w.selectedTab) }
                }),
                MenuAction(title: "Fechar Janela", symbol: "xmark", enabled: has, action: {
                    if let w = w { self.close(w) }
                }),
            ]
        case "editar":
            return [
                MenuAction(title: "Desfazer", symbol: "arrow.uturn.backward", enabled: has, action: {
                    w?.webView.evaluateJavaScript(WebScripts.command("undo"))
                }),
                MenuAction(title: "Refazer", symbol: "arrow.uturn.forward", enabled: has, action: {
                    w?.webView.evaluateJavaScript(WebScripts.command("redo"))
                }),
                .separator,
                MenuAction(title: "Recortar", symbol: "scissors", enabled: has, action: {
                    if let w = w { self.copySelection(w, cut: true) }
                }),
                MenuAction(title: "Copiar", symbol: "doc.on.doc", enabled: has, action: {
                    if let w = w { self.copySelection(w, cut: false) }
                }),
                MenuAction(title: "Colar", symbol: "doc.on.clipboard", action: { self.pasteFromClipboard() }),
                MenuAction(title: "Selecionar Tudo", symbol: "selection.pin.in.out", enabled: has, action: {
                    w?.webView.evaluateJavaScript(WebScripts.command("selectAll"))
                }),
            ]
        case "visualizar":
            return [
                MenuAction(title: "Recarregar Página", symbol: "arrow.clockwise", enabled: has, action: { w?.reloadPage() }),
                .separator,
                MenuAction(title: "Aumentar Zoom", symbol: "plus.magnifyingglass", enabled: has, action: { w?.zoom(by: 0.1) }),
                MenuAction(title: "Diminuir Zoom", symbol: "minus.magnifyingglass", enabled: has, action: { w?.zoom(by: -0.1) }),
                MenuAction(title: "Tamanho Real", symbol: "1.magnifyingglass", enabled: has, action: { w?.resetZoom() }),
                .separator,
                MenuAction(title: "Versão para Computador", symbol: "desktopcomputer", enabled: has,
                           checked: w?.desktopMode ?? false, action: { w?.setDesktopMode(true) }),
                MenuAction(title: "Versão para Celular", symbol: "iphone", enabled: has,
                           checked: has && !(w?.desktopMode ?? true), action: { w?.setDesktopMode(false) }),
                .separator,
                MenuAction(title: (w?.isFullScreen ?? false) ? "Sair da Tela Cheia" : "Entrar em Tela Cheia",
                           symbol: "arrow.up.left.and.arrow.down.right", enabled: has,
                           action: { if let w = w { self.toggleFullScreen(w) } }),
            ]
        case "janela":
            var items: [MenuAction] = [
                MenuAction(title: "Minimizar", symbol: "minus.rectangle", enabled: has, action: {
                    if let w = w { self.minimize(w) }
                }),
                MenuAction(title: (w?.isMaximized ?? false) ? "Restaurar Tamanho" : "Ampliar", symbol: "rectangle.expand.vertical",
                           enabled: has, action: { if let w = w { self.toggleMaximize(w) } }),
                .separator,
                MenuAction(title: "Formato Celular (Vertical)", symbol: "iphone", enabled: has, action: {
                    if let w = w { self.setLayout(w, .phone) }
                }),
                MenuAction(title: "Formato Tela Inteira", symbol: "rectangle.inset.filled", enabled: has, action: {
                    if let w = w { self.setLayout(w, .full) }
                }),
                .separator,
            ]
            items += snapMenuItems(w)
            items.append(.separator)
            for s in 0..<M.spaceCount {
                items.append(MenuAction(title: "Ir para a Mesa \(s + 1)", symbol: "rectangle.split.2x1",
                                        checked: s == currentSpace, action: { self.switchSpace(to: s) }))
            }
            if let w = w {
                items.append(.separator)
                for s in 0..<M.spaceCount where s != w.space {
                    items.append(MenuAction(title: "Mover Janela para a Mesa \(s + 1)", symbol: "arrow.right.square",
                                            action: { self.moveWindow(w, toSpace: s) }))
                }
            }
            items.append(.separator)
            items.append(MenuAction(title: "Trazer Tudo para a Frente", symbol: "macwindow.on.rectangle",
                                    enabled: frontToBack.contains(where: { $0.isMinimized }), action: { self.bringAllToFront() }))
            if !frontToBack.isEmpty { items.append(.separator) }
            for win in frontToBack.prefix(8) {
                items.append(MenuAction(title: win.title, symbol: win.isMinimized ? "minus" : "macwindow",
                                        checked: isFront(win), action: { self.focus(win) }))
            }
            return items
        case "ajuda":
            return [
                MenuAction(title: "Gestos e Atalhos", symbol: "hand.point.up.left", action: { self.helpOpen = true }),
                MenuAction(title: "Sobre o WF Desk", symbol: "info.circle", action: { self.helpOpen = true }),
            ]
        default:
            return []
        }
    }

    private func appMenuItems(_ a: DeskApp) -> [MenuAction] {
        var items: [MenuAction] = []
        let mine = zOrder.reversed().compactMap { id in windows.first(where: { $0.id == id }) }.filter { $0.app.id == a.id }
        for w in mine.prefix(6) {
            let label = w.space == currentSpace ? w.title : "\(w.title) — Mesa \(w.space + 1)"
            items.append(MenuAction(title: label, symbol: "macwindow", checked: isFront(w), action: { self.focus(w) }))
        }
        if !mine.isEmpty { items.append(.separator) }
        if a.kind.opensInWindow {
            items.append(MenuAction(title: mine.isEmpty ? "Abrir" : "Nova Janela", symbol: "plus.rectangle",
                                    action: { self.launch(a) }))
            items.append(MenuAction(title: "Abrir em Formato Celular", symbol: "iphone",
                                    action: { self.launch(a, layout: .phone) }))
            items.append(MenuAction(title: "Abrir em Tela Cheia", symbol: "arrow.up.left.and.arrow.down.right",
                                    action: { self.launch(a, layout: .fullScreen) }))
        } else {
            let isShortcut = a.category == .shortcuts
            items.append(MenuAction(title: isShortcut ? "Executar Atalho" : "Abrir no iPhone",
                                    symbol: isShortcut ? "play.fill" : "iphone", action: { self.launch(a) }))
        }
        items.append(.separator)
        items.append(MenuAction(title: "Manter no Dock", symbol: "pin", checked: pinnedAppIDs.contains(a.id),
                                action: { self.togglePin(a.id) }))
        if !mine.isEmpty {
            items.append(.separator)
            items.append(MenuAction(title: "Ocultar", symbol: "eye.slash", action: { mine.forEach { self.minimize($0) } }))
            items.append(MenuAction(title: "Encerrar", symbol: "xmark.circle", action: { mine.forEach { self.close($0) } }))
        }
        return items
    }

    private func windowMenuItems(_ w: WindowModel) -> [MenuAction] {
        var items: [MenuAction] = [
            MenuAction(title: "Minimizar", symbol: "minus.rectangle", action: { self.minimize(w) }),
            MenuAction(title: w.isMaximized ? "Restaurar Tamanho" : "Ampliar", symbol: "rectangle.expand.vertical",
                       action: { self.toggleMaximize(w) }),
            MenuAction(title: "Entrar em Tela Cheia", symbol: "arrow.up.left.and.arrow.down.right",
                       action: { self.enterFullScreen(w) }),
            .separator,
            MenuAction(title: "Formato Celular (Vertical)", symbol: "iphone", action: { self.setLayout(w, .phone) }),
            MenuAction(title: "Formato Tela Inteira", symbol: "rectangle.inset.filled", action: { self.setLayout(w, .full) }),
            .separator,
            MenuAction(title: "Encaixar à Esquerda", symbol: "rectangle.lefthalf.filled", action: { self.tile(w, .left) }),
            MenuAction(title: "Encaixar à Direita", symbol: "rectangle.righthalf.filled", action: { self.tile(w, .right) }),
            MenuAction(title: "Centralizar", symbol: "rectangle.center.inset.filled", action: { self.centerWindow(w) }),
        ]
        if w.supportsTabs {
            items.append(MenuAction(title: "Nova Aba", symbol: "plus.square.on.square", action: { self.newTab(in: w) }))
        }
        items.append(.separator)
        for s in 0..<M.spaceCount where s != w.space {
            items.append(MenuAction(title: "Mover para a Mesa \(s + 1)", symbol: "arrow.right.square",
                                    action: { self.moveWindow(w, toSpace: s) }))
        }
        items.append(.separator)
        items.append(MenuAction(title: "Fechar Janela", symbol: "xmark", action: { self.close(w) }))
        return items
    }

    private func pageMenuItems(_ w: WindowModel, link: String) -> [MenuAction] {
        var items: [MenuAction] = []
        if !link.isEmpty {
            if w.supportsTabs, let url = URL(string: link) {
                items.append(MenuAction(title: "Abrir Link em Nova Aba", symbol: "plus.square.on.square",
                                        action: { self.newTab(in: w, url: url) }))
            }
            items.append(MenuAction(title: "Abrir Link em Nova Janela", symbol: "plus.rectangle.on.rectangle",
                                    action: { self.openInBrowser(link) }))
            items.append(MenuAction(title: "Copiar Link", symbol: "link", action: {
                UIPasteboard.general.string = link
                self.showToast("Link copiado", log: false)
            }))
            items.append(.separator)
        }
        items += [
            MenuAction(title: "Voltar", symbol: "chevron.left", enabled: w.canGoBack, action: { _ = w.webView.goBack() }),
            MenuAction(title: "Avançar", symbol: "chevron.right", enabled: w.canGoForward, action: { _ = w.webView.goForward() }),
            MenuAction(title: "Recarregar", symbol: "arrow.clockwise", action: { w.reloadPage() }),
            .separator,
            MenuAction(title: "Copiar", symbol: "doc.on.doc", action: { self.copySelection(w, cut: false) }),
            MenuAction(title: "Colar", symbol: "doc.on.clipboard", action: { self.pasteFromClipboard() }),
            MenuAction(title: "Selecionar Tudo", symbol: "selection.pin.in.out", action: {
                w.webView.evaluateJavaScript(WebScripts.command("selectAll"))
            }),
            .separator,
            MenuAction(title: w.desktopMode ? "Ver Versão para Celular" : "Ver Versão para Computador",
                       symbol: w.desktopMode ? "iphone" : "desktopcomputer", action: { w.setDesktopMode(!w.desktopMode) }),
            MenuAction(title: w.isFullScreen ? "Sair da Tela Cheia" : "Entrar em Tela Cheia",
                       symbol: "arrow.up.left.and.arrow.down.right", action: { self.toggleFullScreen(w) }),
        ]
        return items
    }

    private func widgetMenuItems(_ widget: WidgetItem) -> [MenuAction] {
        var items: [MenuAction] = []
        if widget.kind == .reminders {
            items.append(MenuAction(title: "Limpar Concluídos", symbol: "checkmark.circle", action: {
                self.updateWidget(widget.id) { w in
                    w.setReminders(w.reminders.filter { !$0.done })
                }
            }))
            items.append(.separator)
        }
        if widget.kind == .news {
            items.append(MenuAction(title: "Atualizar Notícias", symbol: "arrow.clockwise",
                                    action: { NewsService.shared.refresh(force: true) }))
            items.append(.separator)
        }
        items += [
            MenuAction(title: "Remover Widget", symbol: "minus.circle", action: { self.removeWidget(widget.id) }),
            .separator,
            MenuAction(title: "Organizar Widgets", symbol: "square.grid.2x2", action: { self.arrangeWidgets() }),
            MenuAction(title: "Editar Widgets…", symbol: "slider.horizontal.3", action: { self.openPhoneSettings.send() }),
        ]
        return items
    }

    private func desktopMenuItems(at p: CGPoint) -> [MenuAction] {
        var items: [MenuAction] = [
            MenuAction(title: "Alterar Papel de Parede…", symbol: "photo", action: { self.openPhoneSettings.send() }),
            MenuAction(title: "Abrir Arquivos", symbol: "folder", action: { if let a = self.app("arquivos") { self.launch(a) } }),
            MenuAction(title: "Nova Pasta na Mesa", symbol: "folder.badge.plus", action: { self.newDesktopFolder() }),
            MenuAction(title: "Importar Arquivos para a Mesa…", symbol: "square.and.arrow.down",
                       action: { self.requestImport.send("Mesa") }),
            .separator,
        ]
        for kind in WidgetKind.allCases {
            items.append(MenuAction(title: "Adicionar \(kind.title)", symbol: kind.symbol,
                                    action: { self.addWidget(kind, at: p) }))
        }
        items += [
            .separator,
            MenuAction(title: "Organizar Widgets", symbol: "square.grid.2x2", enabled: !widgets.isEmpty,
                       action: { self.arrangeWidgets() }),
            MenuAction(title: draw.active ? "Sair do Modo Desenho" : "Modo Desenho", symbol: "pencil.tip",
                       action: { self.toggleDrawMode() }),
        ]
        if !draw.strokes.isEmpty {
            items.append(MenuAction(title: "Salvar Desenho em Arquivos", symbol: "square.and.arrow.down",
                                    action: { self.saveDrawing() }))
            items.append(MenuAction(title: "Apagar Desenho", symbol: "trash", action: { self.draw.clear() }))
        }
        return items
    }

    private func updateWidget(_ id: UUID, _ change: (inout WidgetItem) -> Void) {
        guard let i = widgets.firstIndex(where: { $0.id == id }) else { return }
        var w = widgets[i]
        change(&w)
        widgets[i] = w
    }

    // MARK: - Copiar e colar

    private func copySelection(_ w: WindowModel, cut: Bool) {
        w.webView.evaluateJavaScript(WebScripts.selectedText) { [weak self] result, _ in
            guard let text = result as? String, !text.isEmpty else {
                self?.showToast("Nada selecionado", log: false)
                return
            }
            UIPasteboard.general.string = text
            if cut { w.webView.evaluateJavaScript(WebScripts.command("delete")) }
            self?.showToast(cut ? "Recortado" : "Copiado", log: false)
        }
    }

    func copyFromFront() {
        if let w = frontWindow { copySelection(w, cut: false) }
    }

    func pasteFromClipboard() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else {
            showToast("Nada para colar", log: false)
            return
        }
        if keyboardTarget == .idle, let w = frontWindow {
            w.webView.evaluateJavaScript(WebScripts.insert(text))
        } else {
            typeText(text)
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

    func beginAddressEdit(_ w: WindowModel) {
        if w.isFullScreen { exitFullScreen(w) }
        setTarget(.address(w.id))
        w.isEditingAddress = true
        w.addressReplaceOnType = true
    }

    func focusAddressBar() {
        if let w = frontWindow { beginAddressEdit(w) }
    }

    func typeText(_ text: String) {
        guard !locked else { return }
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
            guard let widget = widgets.first(where: { $0.id == id }) else { return }
            if widget.kind == .reminders {
                updateWidget(id) { w in
                    for ch in text {
                        if ch == "\n" {
                            let item = w.extra.trimmingCharacters(in: .whitespaces)
                            if !item.isEmpty {
                                var list = w.reminders
                                list.append((done: false, text: item))
                                w.setReminders(list)
                            }
                            w.extra = ""
                        } else {
                            w.extra.append(ch)
                        }
                    }
                }
            } else {
                updateWidget(id) { $0.text += text }
            }
        }
    }

    func deleteBackward() {
        guard !locked else { return }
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
            updateWidget(id) { w in
                if w.kind == .reminders {
                    if !w.extra.isEmpty { w.extra.removeLast() }
                } else if !w.text.isEmpty {
                    w.text.removeLast()
                }
            }
        }
    }

    /// Tecla física enviada para a página da frente (jogos e atalhos dos sites).
    /// Retorna false quando a tecla deve seguir o caminho normal (digitação).
    func forwardKey(down: Bool, key: String, code: String, keyCode: Int, shift: Bool) -> Bool {
        guard !locked, keyboardTarget == .idle, popup == nil, !launchpadOpen, let w = frontWindow else { return false }
        w.webView.evaluateJavaScript(WebScripts.key(down ? "keydown" : "keyup", key: key, code: code,
                                                    keyCode: keyCode, shift: shift))
        return true
    }

    /// Esc: fecha menus, Launchpad, ajuda ou sai da tela cheia.
    func escapePressed() -> Bool {
        if popup != nil { popup = nil; return true }
        if helpOpen { helpOpen = false; return true }
        if panel != nil { closePanel(); return true }
        if launchpadOpen { toggleLaunchpad(); return true }
        if keyboardTarget != .idle { setTarget(.idle); return true }
        return false
    }

    // MARK: - Mouse

    private func clamped(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(max(0, p.x), screenSize.width - 2),
                y: min(max(0, p.y), screenSize.height - 2))
    }

    func moveCursor(by delta: CGSize) {
        let p0 = pointer.position
        let p = clamped(CGPoint(x: p0.x + delta.width * cursorSpeed, y: p0.y + delta.height * cursorSpeed))

        // Dock escondido em tela cheia: aparece ao encostar na borda de baixo.
        if chromeHidden {
            if p.y >= screenSize.height - 4 {
                dockRevealed = true
            } else if dockRevealed && !dockFrame.insetBy(dx: -30, dy: -40).contains(p) {
                dockRevealed = false
            }
        } else {
            dockRevealed = false
        }

        pointer.position = p
        if draw.active { draw.add(p) }
        continueDrag()
        updateCursorShape(at: p)

        // Com um menu da barra aberto, passar sobre outro título troca de menu.
        if let menu = popup, menu.source.hasPrefix("menubar:"), menuBarFrame.contains(p),
           let hit = menuBarPlaced().first(where: { $0.rect.contains(p) }),
           menu.source != "menubar:\(hit.item.id)" {
            openMenuBarMenu(hit)
        }
    }

    private func updateCursorShape(at p: CGPoint) {
        var shape: CursorShape = .arrow
        switch drag {
        case .resize(_, let edges, _, _):
            shape = edges.shape
        case .none:
            if popup == nil, panel == nil, !launchpadOpen, !draw.active,
               !(menuBarVisible(p) && menuBarFrame.contains(p)),
               !(dockVisible && dockFrame.contains(p)),
               let w = windowAt(p) {
                shape = resizeEdges(w, at: p).shape
            }
        default:
            break
        }
        if pointer.shape != shape { pointer.shape = shape }
    }

    func click() {
        pointer.flash()
        guard !locked else { return }
        handleClick(at: pointer.position)
    }

    private func handleClick(at p: CGPoint) {
        if helpOpen {
            helpOpen = false
            return
        }

        // Central de Controle / Notificações abertas
        if let kind = panel {
            let frame = panelFrame(kind)
            if frame.contains(p) {
                let local = CGPoint(x: p.x - frame.minX, y: p.y - frame.minY)
                if kind == .control { controlPanelClick(local) } else { notificationPanelClick(local) }
                return
            }
            closePanel()
            if clockFrame.contains(p) && kind != .notifications { openPanel(.notifications) }
            if controlButtonFrame.contains(p) && kind != .control { openPanel(.control) }
            return
        }

        // Menu aberto (barra de menus ou clique direito)
        if let menu = popup {
            if let placed = popupEntries(menu).first(where: { !$0.item.isSeparator && $0.rect.contains(p) }) {
                popup = nil
                if placed.item.enabled { placed.item.action?() }
                return
            }
            popup = nil
            if menuBarFrame.contains(p), let hit = menuBarPlaced().first(where: { $0.rect.contains(p) }),
               menu.source != "menubar:\(hit.item.id)" {
                openMenuBarMenu(hit)
            }
            return
        }

        // Launchpad aberto
        if launchpadOpen {
            if let placed = launchpadPlaced().first(where: { $0.rect.insetBy(dx: 16, dy: 8).contains(p) }) {
                animate { launchpadOpen = false }
                launch(placed.item)
                return
            }
            animate { launchpadOpen = false }
            return
        }

        // Barra de menus
        if menuBarVisible(p) && menuBarFrame.contains(p) {
            if controlButtonFrame.contains(p) { openPanel(.control); return }
            if clockFrame.contains(p) { openPanel(.notifications); return }
            if let space = spacesPlaced().first(where: { $0.rect.insetBy(dx: -2, dy: -4).contains(p) }) {
                switchSpace(to: space.item)
                return
            }
            if let hit = menuBarPlaced().first(where: { $0.rect.contains(p) }) {
                openMenuBarMenu(hit)
            }
            return
        }

        // Dock
        if dockVisible {
            if let placed = dockHit(p) {
                dockTapped(placed.item)
                return
            }
            if dockFrame.contains(p) { return }
        }

        // Janelas (da frente para trás)
        if let w = windowAt(p) {
            focus(w)
            handleWindowClick(w, at: p)
            return
        }

        // Widgets
        if let widget = widgets.last(where: { widgetFrame($0).contains(p) }) {
            widgetClicked(widget, at: CGPoint(x: p.x - widget.origin.x, y: p.y - widget.origin.y))
            return
        }

        // Ícones da Mesa (dois cliques abrem)
        if let file = desktopIconAt(p) {
            desktopIconClicked(file)
            return
        }

        selectedDesktopFile = nil
        setTarget(.idle)
    }

    private func widgetClicked(_ widget: WidgetItem, at local: CGPoint) {
        switch widget.kind {
        case .notes:
            setTarget(.note(widget.id))
        case .reminders:
            let size = widget.kind.size
            if local.y >= size.height - WidgetGeo.pad - 30 {
                setTarget(.note(widget.id))
                return
            }
            let row = Int((local.y - WidgetGeo.reminderTop) / WidgetGeo.reminderRow)
            let list = widget.reminders
            if local.y >= WidgetGeo.reminderTop, row >= 0, row < min(list.count, WidgetGeo.reminderMax) {
                updateWidget(widget.id) { w in
                    var items = w.reminders
                    items[row].done.toggle()
                    w.setReminders(items)
                }
            }
            setTarget(.idle)
        case .news:
            let row = Int((local.y - WidgetGeo.newsTop) / WidgetGeo.newsRow)
            let items = NewsService.shared.items
            if local.y >= WidgetGeo.newsTop, row >= 0, row < min(items.count, WidgetGeo.newsMax) {
                openInBrowser(items[row].link)
            }
            setTarget(.idle)
        case .music:
            let music = MusicService.shared
            if WidgetGeo.musicButton(0).contains(local) { music.previous() }
            if WidgetGeo.musicButton(1).contains(local) { music.togglePlay() }
            if WidgetGeo.musicButton(2).contains(local) { music.next() }
            setTarget(.idle)
        default:
            setTarget(.idle)
        }
    }

    /// Clique direito (toque com dois dedos no touchpad).
    func rightClick() {
        pointer.flash()
        guard !locked else { return }
        let p = pointer.position
        if popup != nil { popup = nil; return }
        if helpOpen { helpOpen = false; return }
        if panel != nil { closePanel(); return }

        if launchpadOpen {
            if let placed = launchpadPlaced().first(where: { $0.rect.insetBy(dx: 16, dy: 8).contains(p) }) {
                showMenu(appMenuItems(placed.item), at: p)
            }
            return
        }
        if menuBarVisible(p) && menuBarFrame.contains(p) { return }

        if dockVisible, let placed = dockHit(p) {
            switch placed.item {
            case .launchpad:
                showMenu([MenuAction(title: "Abrir Launchpad", symbol: "square.grid.3x3.fill",
                                     action: { self.toggleLaunchpad() })], at: p)
            case .app(let id):
                if let a = app(id) { showMenu(appMenuItems(a), at: p) }
            case .separator:
                break
            }
            return
        }

        if let w = windowAt(p) {
            focus(w)
            let f = w.frame
            let c = contentRect(w)
            if c.contains(p) {
                let local = CGPoint(x: p.x - c.minX, y: p.y - c.minY)
                w.webView.evaluateJavaScript(WebScripts.link(at: local)) { [weak self] result, _ in
                    guard let self = self else { return }
                    self.showMenu(self.pageMenuItems(w, link: (result as? String) ?? ""), at: p)
                }
            } else if WinGeo.title(f).contains(p) || (w.showsTabBar && WinGeo.tabBar(f).contains(p)) {
                showMenu(windowMenuItems(w), at: p)
            }
            return
        }

        if let widget = widgets.last(where: { widgetFrame($0).contains(p) }) {
            showMenu(widgetMenuItems(widget), at: p)
            return
        }

        if let file = desktopIconAt(p) {
            selectedDesktopFile = file
            showMenu(desktopIconMenuItems(file), at: p)
            return
        }

        showMenu(desktopMenuItems(at: p), at: p)
    }

    private func dockTapped(_ item: DockItem) {
        switch item {
        case .separator:
            break
        case .launchpad:
            toggleLaunchpad()
        case .app(let id):
            guard let a = app(id) else { return }
            let mine = zOrder.reversed().compactMap { zid in windows.first(where: { $0.id == zid }) }
                .filter { $0.app.id == id }
            if a.kind.opensInWindow, let w = mine.first(where: { $0.space == currentSpace }) ?? mine.first {
                focus(w)
            } else {
                launch(a)
            }
        }
    }

    private func handleWindowClick(_ w: WindowModel, at p: CGPoint) {
        let f = w.frame
        if !w.isFullScreen {
            if WinGeo.light(f, 0).contains(p) { close(w); return }
            if WinGeo.light(f, 1).contains(p) { minimize(w); return }
            if WinGeo.light(f, 2).contains(p) { toggleFullScreen(w); return }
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
            if w.supportsTabs && WinGeo.newTabButton(f).contains(p) { newTab(in: w); return }
            if reloadRect(w).contains(p) {
                setTarget(.idle)
                if w.webView.isLoading { w.webView.stopLoading() } else { w.reloadPage() }
                return
            }
            if addressRect(w).contains(p) { beginAddressEdit(w); return }
            if WinGeo.title(f).contains(p) {
                if let last = lastTitleClick, last.id == w.id, Date().timeIntervalSince(last.time) < 0.45 {
                    lastTitleClick = nil
                    toggleMaximize(w)
                } else {
                    lastTitleClick = (w.id, Date())
                }
                return
            }
        }

        // Barra de abas
        if w.showsTabBar && WinGeo.tabBar(f).contains(p) {
            for i in 0..<w.tabs.count {
                let r = WinGeo.tab(f, i, w.tabs.count)
                if WinGeo.tabClose(r).contains(p) { closeTab(w, i); return }
                if r.contains(p) { selectTab(w, i); return }
            }
            return
        }

        let c = contentRect(w)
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
        guard !locked, !launchpadOpen else { return }
        let p = pointer.position
        guard let w = windowAt(p) else { return }
        let c = contentRect(w)
        guard c.contains(p) else { return }
        let local = CGPoint(x: p.x - c.minX, y: p.y - c.minY)
        w.webView.evaluateJavaScript(WebScripts.scroll(at: local, dx: delta.width, dy: delta.height))
    }

    // Arrastar: mover janela/widget ou redimensionar janela pelo canto.
    func pressBegan() {
        pointer.pressed = true
        guard !locked else { return }
        let p = pointer.position
        guard popup == nil, !launchpadOpen, !helpOpen, !draw.active else { return }

        // Controles deslizantes da Central de Controle
        if panel == .control {
            let frame = controlPanelFrame
            let local = CGPoint(x: p.x - frame.minX, y: p.y - frame.minY)
            if ControlGeo.brightnessBlock.contains(local) {
                drag = .slider(.brightness)
                setSlider(.brightness, sliderValue(ControlGeo.brightnessBlock, at: local))
            } else if ControlGeo.volumeBlock.contains(local) {
                drag = .slider(.volume)
                setSlider(.volume, sliderValue(ControlGeo.volumeBlock, at: local))
            }
            return
        }
        if panel != nil { return }
        if menuBarVisible(p) && menuBarFrame.contains(p) { return }
        if dockVisible && dockFrame.contains(p) { return }

        if let w = windowAt(p) {
            focus(w)
            let f = w.frame
            guard !w.isFullScreen else { return }

            // Bordas e cantos: redimensionar
            let edges = resizeEdges(w, at: p)
            if edges.any {
                if w.isMaximized { w.isMaximized = false }
                w.isTiled = false
                drag = .resize(w, edges, w.frame, p)
                return
            }

            let onControl = WinGeo.lights(f).contains(p) || WinGeo.back(f).contains(p)
                || WinGeo.forward(f).contains(p) || addressRect(w).contains(p)
                || (w.supportsTabs && WinGeo.newTabButton(f).contains(p))
            if WinGeo.title(f).contains(p) && !onControl {
                // Janela ampliada ou encaixada volta ao tamanho anterior ao ser arrastada.
                if w.isMaximized || w.isTiled {
                    let r = w.restoreFrame
                    let ratio = f.width > 0 ? (p.x - f.minX) / f.width : 0.5
                    w.isMaximized = false
                    w.isTiled = false
                    w.frame = CGRect(x: p.x - r.width * ratio, y: max(M.menuBar, p.y - M.titleBar / 2),
                                     width: r.width, height: r.height)
                }
                drag = .move(w, CGSize(width: p.x - w.frame.minX, height: p.y - w.frame.minY))
            }
            return
        }

        if let widget = widgets.last(where: { widgetFrame($0).contains(p) }) {
            // Traz o widget para cima dos outros enquanto arrasta.
            if let i = widgets.firstIndex(where: { $0.id == widget.id }), i != widgets.count - 1 {
                let item = widgets.remove(at: i)
                widgets.append(item)
            }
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
            let preview = snapZone(at: p).map { snapRect($0) }
            if preview != snapPreview {
                withAnimation(.easeOut(duration: 0.15)) { snapPreview = preview }
            }
        case .resize(let w, let edges, let start, let origin):
            let dx = p.x - origin.x
            let dy = p.y - origin.y
            let minW = M.minWindow.width
            let minH = M.minWindow.height
            var f = start
            if edges.left {
                let x = min(start.maxX - minW, start.minX + dx)
                f.origin.x = x
                f.size.width = start.maxX - x
            } else if edges.right {
                f.size.width = max(minW, start.width + dx)
            }
            if edges.top {
                let y = max(area.minY, min(start.maxY - minH, start.minY + dy))
                f.origin.y = y
                f.size.height = start.maxY - y
            } else if edges.bottom {
                f.size.height = max(minH, min(start.height + dy, area.maxY - start.minY))
            }
            w.frame = f
        case .slider(let kind):
            let frame = controlPanelFrame
            let local = CGPoint(x: p.x - frame.minX, y: p.y - frame.minY)
            setSlider(kind, sliderValue(kind == .brightness ? ControlGeo.brightnessBlock : ControlGeo.volumeBlock, at: local))
        case .widget(let id, let grab):
            guard let i = widgets.firstIndex(where: { $0.id == id }) else { return }
            let size = widgets[i].kind.size
            widgets[i].origin = CGPoint(x: min(max(area.minX, p.x - grab.width), area.maxX - size.width),
                                        y: min(max(area.minY, p.y - grab.height), area.maxY - size.height))
        }
    }

    func pressEnded() {
        pointer.pressed = false
        // Soltar a janela numa borda = encaixar (topo = ampliar).
        if case .move(let w, _) = drag, let zone = snapZone(at: pointer.position) {
            tile(w, zone)
        }
        if snapPreview != nil {
            withAnimation(.easeOut(duration: 0.15)) { snapPreview = nil }
        }
        drag = .none
    }
}
