import SwiftUI
import Combine
import WebKit

/// Para onde vai o que é digitado.
enum KeyboardTarget: Equatable {
    case idle
    case address(UUID)
    case web(UUID)

    var windowID: UUID? {
        switch self {
        case .idle: return nil
        case .address(let id), .web(let id): return id
        }
    }
}

/// Cursor separado do resto do estado para não redesenhar a tela toda a cada movimento.
final class PointerModel: ObservableObject {
    @Published var position = CGPoint(x: 600, y: 400)
    @Published var pressed = false

    func flash() {
        pressed = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.pressed = false
        }
    }
}

/// Medidas da interface. Usadas tanto para desenhar quanto para saber onde o clique caiu.
enum L {
    static let taskbar: CGFloat = 52
    static let titleBar: CGFloat = 38
    static let toolbar: CGFloat = 40
    static var chrome: CGFloat { titleBar + toolbar }
    static let control: CGFloat = 46
    static let resize: CGFloat = 22
    static let minWindow = CGSize(width: 360, height: 300)
    static let iconCell = CGSize(width: 96, height: 104)
    static let iconOrigin = CGPoint(x: 20, y: 20)
    static let startMenu = CGSize(width: 600, height: 560)
    static let startColumns = 5
    static let startCell = CGSize(width: 108, height: 100)
    static let startGridOrigin = CGPoint(x: 30, y: 70)
    static let taskButton = CGSize(width: 190, height: 40)
}

/// Áreas clicáveis de uma janela, a partir do retângulo dela.
enum WinGeo {
    static func title(_ f: CGRect) -> CGRect { CGRect(x: f.minX, y: f.minY, width: f.width, height: L.titleBar) }
    static func controls(_ f: CGRect) -> CGRect { CGRect(x: f.maxX - 3 * L.control, y: f.minY, width: 3 * L.control, height: L.titleBar) }
    static func minimize(_ f: CGRect) -> CGRect { CGRect(x: f.maxX - 3 * L.control, y: f.minY, width: L.control, height: L.titleBar) }
    static func maximize(_ f: CGRect) -> CGRect { CGRect(x: f.maxX - 2 * L.control, y: f.minY, width: L.control, height: L.titleBar) }
    static func close(_ f: CGRect) -> CGRect { CGRect(x: f.maxX - L.control, y: f.minY, width: L.control, height: L.titleBar) }
    static func back(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 8, y: f.minY + L.titleBar + 4, width: 32, height: 32) }
    static func forward(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 44, y: f.minY + L.titleBar + 4, width: 32, height: 32) }
    static func reload(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 80, y: f.minY + L.titleBar + 4, width: 32, height: 32) }
    static func address(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 124, y: f.minY + L.titleBar + 4, width: max(40, f.width - 136), height: 32) }
    static func content(_ f: CGRect) -> CGRect { CGRect(x: f.minX, y: f.minY + L.chrome, width: f.width, height: max(0, f.height - L.chrome)) }
    static func resize(_ f: CGRect) -> CGRect { CGRect(x: f.maxX - L.resize, y: f.maxY - L.resize, width: L.resize, height: L.resize) }
}

final class DesktopState: ObservableObject {
    static let shared = DesktopState()

    @Published var windows: [WindowModel] = []      // ordem de abertura (barra de tarefas)
    @Published var zOrder: [UUID] = []              // ordem de empilhamento (último = na frente)
    @Published var startMenuOpen = false
    @Published var keyboardTarget: KeyboardTarget = .idle
    @Published var externalConnected = false
    @Published var screenSize = CGSize(width: 1920, height: 1080)

    let pointer = PointerModel()
    let apps: [DeskApp] = AppCatalog.all

    private enum DragMode {
        case none
        case move(WindowModel, CGSize)
        case resize(WindowModel)
    }
    private var drag: DragMode = .none

    // MARK: - Geometria

    var desktopArea: CGRect {
        CGRect(x: 0, y: 0, width: screenSize.width, height: max(200, screenSize.height - L.taskbar))
    }
    var taskbarFrame: CGRect {
        CGRect(x: 0, y: screenSize.height - L.taskbar, width: screenSize.width, height: L.taskbar)
    }
    var startButtonFrame: CGRect {
        CGRect(x: 8, y: taskbarFrame.minY + 6, width: 40, height: 40)
    }
    func taskButtonFrame(_ index: Int) -> CGRect {
        CGRect(x: 60 + CGFloat(index) * (L.taskButton.width + 6), y: taskbarFrame.minY + 6,
               width: L.taskButton.width, height: L.taskButton.height)
    }
    private var iconRows: Int {
        max(1, Int((desktopArea.height - L.iconOrigin.y) / L.iconCell.height))
    }
    func iconFrame(_ index: Int) -> CGRect {
        let col = index / iconRows
        let row = index % iconRows
        return CGRect(x: L.iconOrigin.x + CGFloat(col) * L.iconCell.width,
                      y: L.iconOrigin.y + CGFloat(row) * L.iconCell.height,
                      width: L.iconCell.width, height: L.iconCell.height)
    }
    var startMenuFrame: CGRect {
        let h = min(L.startMenu.height, desktopArea.height - 20)
        return CGRect(x: 10, y: taskbarFrame.minY - 10 - h, width: L.startMenu.width, height: h)
    }
    func startItemFrame(_ index: Int) -> CGRect {
        let m = startMenuFrame
        let col = index % L.startColumns
        let row = index / L.startColumns
        return CGRect(x: m.minX + L.startGridOrigin.x + CGFloat(col) * L.startCell.width,
                      y: m.minY + L.startGridOrigin.y + CGFloat(row) * L.startCell.height,
                      width: L.startCell.width, height: L.startCell.height)
    }
    var startCloseAllFrame: CGRect {
        let m = startMenuFrame
        return CGRect(x: m.minX + 24, y: m.maxY - 56, width: 240, height: 40)
    }

    func updateScreen(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        if size != screenSize { screenSize = size }
        for w in windows where w.isMaximized { w.frame = desktopArea }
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

    func open(_ app: DeskApp) {
        startMenuOpen = false
        let area = desktopArea
        let cascade = CGFloat(windows.count % 6) * 28
        let model: WindowModel

        switch app.orientation {
        case .landscape:
            // Apps horizontais: abrem em tela cheia.
            let w = min(1280, area.width - 80)
            let h = min(780, area.height - 80)
            model = WindowModel(app: app, frame: area, maximized: true)
            model.restoreFrame = CGRect(x: (area.width - w) / 2 + cascade, y: 40 + cascade, width: w, height: h)
        case .portrait:
            // Apps verticais: abrem numa janela em pé, do tamanho de um celular.
            let h = min(900, area.height - 40)
            let w = min(430, area.width - 40)
            let f = CGRect(x: (area.width - w) / 2 + cascade, y: max(10, (area.height - h) / 2), width: w, height: h)
            model = WindowModel(app: app, frame: f, maximized: false)
        }

        windows.append(model)
        zOrder.append(model.id)
        setTarget(.idle)
        if app.id == "navegador" { beginAddressEdit(model) }
    }

    func close(_ w: WindowModel) {
        if keyboardTarget.windowID == w.id { setTarget(.idle) }
        w.teardown()
        windows.removeAll { $0.id == w.id }
        zOrder.removeAll { $0 == w.id }
    }

    func closeAll() {
        setTarget(.idle)
        windows.forEach { $0.teardown() }
        windows = []
        zOrder = []
    }

    func focus(_ w: WindowModel) {
        if w.isMinimized { w.isMinimized = false }
        if zOrder.last != w.id {
            zOrder.removeAll { $0 == w.id }
            zOrder.append(w.id)
        }
        objectWillChange.send()
    }

    func minimize(_ w: WindowModel) {
        if keyboardTarget.windowID == w.id { setTarget(.idle) }
        w.isMinimized = true
        objectWillChange.send()
    }

    func maximize(_ w: WindowModel) {
        guard !w.isMaximized else { return }
        w.restoreFrame = w.frame
        w.frame = desktopArea
        w.isMaximized = true
    }

    func toggleMaximize(_ w: WindowModel) {
        if w.isMaximized {
            w.isMaximized = false
            w.frame = w.restoreFrame
        } else {
            maximize(w)
        }
    }

    func toggleStartMenu() {
        startMenuOpen.toggle()
        if startMenuOpen { setTarget(.idle) }
    }

    func goBackInFrontWindow() {
        guard let w = frontWindow, w.webView.canGoBack else { return }
        w.webView.goBack()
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
        }
    }

    // MARK: - Mouse

    private func clamped(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(max(0, p.x), screenSize.width - 2),
                y: min(max(0, p.y), screenSize.height - 2))
    }

    func moveCursor(by delta: CGSize) {
        let p = pointer.position
        pointer.position = clamped(CGPoint(x: p.x + delta.width, y: p.y + delta.height))
        continueDrag()
    }

    func click() {
        pointer.flash()
        handleClick(at: pointer.position)
    }

    private func handleClick(at p: CGPoint) {
        // Menu Iniciar aberto
        if startMenuOpen {
            if startButtonFrame.contains(p) { startMenuOpen = false; return }
            if startMenuFrame.contains(p) {
                for (i, app) in apps.enumerated() where startItemFrame(i).contains(p) {
                    open(app)
                    return
                }
                if startCloseAllFrame.contains(p) {
                    closeAll()
                    startMenuOpen = false
                }
                return
            }
            startMenuOpen = false
            return
        }

        // Barra de tarefas
        if p.y >= taskbarFrame.minY {
            if startButtonFrame.contains(p) { toggleStartMenu(); return }
            for (i, w) in windows.enumerated() where taskButtonFrame(i).contains(p) {
                if w.isMinimized { focus(w) }
                else if isFront(w) { minimize(w) }
                else { focus(w) }
                return
            }
            return
        }

        // Janelas (da frente para trás)
        for w in frontToBack where !w.isMinimized && w.frame.contains(p) {
            focus(w)
            handleWindowClick(w, at: p)
            return
        }

        // Atalhos da área de trabalho
        for (i, app) in apps.enumerated() where iconFrame(i).contains(p) {
            open(app)
            return
        }

        setTarget(.idle)
    }

    private func handleWindowClick(_ w: WindowModel, at p: CGPoint) {
        let f = w.frame
        if WinGeo.close(f).contains(p) { close(w); return }
        if WinGeo.maximize(f).contains(p) { toggleMaximize(w); return }
        if WinGeo.minimize(f).contains(p) { minimize(w); return }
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
        guard !startMenuOpen, p.y < taskbarFrame.minY else { return }
        guard let w = frontToBack.first(where: { !$0.isMinimized && $0.frame.contains(p) }) else { return }
        let c = WinGeo.content(w.frame)
        guard c.contains(p) else { return }
        let local = CGPoint(x: p.x - c.minX, y: p.y - c.minY)
        w.webView.evaluateJavaScript(WebScripts.scroll(at: local, dx: delta.width, dy: delta.height))
    }

    // Segurar e arrastar: mover janela pela barra de título ou redimensionar pelo canto.
    func pressBegan() {
        pointer.pressed = true
        let p = pointer.position
        guard !startMenuOpen, p.y < taskbarFrame.minY else { return }
        guard let w = frontToBack.first(where: { !$0.isMinimized && $0.frame.contains(p) }) else { return }
        focus(w)
        let f = w.frame
        if !w.isMaximized && WinGeo.resize(f).contains(p) {
            drag = .resize(w)
            return
        }
        if WinGeo.title(f).contains(p) && !WinGeo.controls(f).contains(p) {
            if w.isMaximized {
                let r = w.restoreFrame
                w.isMaximized = false
                w.frame = CGRect(x: p.x - r.width / 2, y: max(0, p.y - L.titleBar / 2), width: r.width, height: r.height)
            }
            drag = .move(w, CGSize(width: p.x - w.frame.minX, height: p.y - w.frame.minY))
        }
    }

    private func continueDrag() {
        let p = pointer.position
        switch drag {
        case .none:
            break
        case .move(let w, let grab):
            var f = w.frame
            f.origin.x = p.x - grab.width
            f.origin.y = min(max(0, p.y - grab.height), desktopArea.maxY - L.titleBar)
            w.frame = f
        case .resize(let w):
            var f = w.frame
            f.size.width = max(L.minWindow.width, p.x - f.minX)
            f.size.height = max(L.minWindow.height, min(p.y, desktopArea.maxY) - f.minY)
            w.frame = f
        }
    }

    func pressEnded() {
        pointer.pressed = false
        // Soltar a janela no topo da tela = maximizar.
        if case .move(let w, _) = drag, pointer.position.y <= 4 {
            maximize(w)
        }
        drag = .none
    }
}
