import SwiftUI
import WebKit
import UIKit

extension View {
    /// Posiciona a view exatamente no retângulo (dentro de um ZStack alinhado em .topLeading).
    func place(_ r: CGRect) -> some View {
        frame(width: max(0, r.width), height: max(0, r.height))
            .offset(x: r.minX, y: r.minY)
    }
}

// MARK: - Área de trabalho

struct DesktopView: View {
    @EnvironmentObject var state: DesktopState

    var body: some View {
        GeometryReader { geo in
            let full = CGRect(origin: .zero, size: geo.size)
            ZStack(alignment: .topLeading) {
                WallpaperView(choice: state.wallpaper, photo: state.wallpaperImage)
                    .frame(width: geo.size.width, height: geo.size.height)

                ForEach(state.widgets) { item in
                    WidgetView(item: item, editing: state.keyboardTarget == .note(item.id))
                        .id("\(item.id.uuidString)-\(state.fontChoice)-\(state.themeID)")
                        .place(state.widgetFrame(item))
                }

                ForEach(state.desktopIconsPlaced()) { placed in
                    DesktopFileIcon(url: placed.item, selected: state.selectedDesktopFile == placed.item)
                        .place(placed.rect)
                }

                ForEach(state.windows) { window in
                    WindowView(model: window, isActive: state.isFront(window), pointer: state.pointer,
                               spaceOffset: CGFloat(window.space - state.currentSpace) * geo.size.width)
                        .zIndex(state.zIndex(of: window))
                }

                if let preview = state.snapPreview {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(state.accent.opacity(0.18))
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.ultraThinMaterial))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(state.accent.opacity(0.8), lineWidth: 2))
                        .place(preview)
                        .allowsHitTesting(false)
                        .zIndex(8_400)
                }

                DrawingLayer(draw: state.draw)
                    .frame(width: full.width, height: full.height, alignment: .topLeading)
                    .allowsHitTesting(false)
                    .zIndex(8_500)

                ChromeLayer(pointer: state.pointer)
                    .frame(width: full.width, height: full.height, alignment: .topLeading)
                    .zIndex(9_000)

                Group {
                    if state.launchpadOpen {
                        LaunchpadView(pointer: state.pointer)
                            .frame(width: full.width, height: full.height, alignment: .topLeading)
                            .transition(.opacity.combined(with: .scale(scale: 1.04)))
                            .zIndex(9_400)
                    }

                    if state.panel == .control {
                        ControlCenterView()
                            .place(state.controlPanelFrame)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                            .zIndex(9_500)
                    }

                    if state.panel == .notifications {
                        NotificationCenterView()
                            .place(state.notificationPanelFrame)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                            .zIndex(9_500)
                    }

                    if let menu = state.popup {
                        PopupMenuView(menu: menu, pointer: state.pointer)
                            .frame(width: full.width, height: full.height, alignment: .topLeading)
                            .zIndex(9_600)
                    }

                    if state.helpOpen {
                        HelpPanel()
                            .frame(width: full.width, height: full.height, alignment: .topLeading)
                            .transition(.opacity)
                            .zIndex(9_700)
                    }

                    if let message = state.toast {
                        ToastView(message: message)
                            .place(CGRect(x: geo.size.width / 2 - 320, y: M.menuBar + 14, width: 640, height: 40))
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .zIndex(9_800)
                    }

                    if state.locked {
                        LockScreenView()
                            .frame(width: full.width, height: full.height, alignment: .topLeading)
                            .transition(.opacity)
                            .zIndex(15_000)
                    }
                }

                CursorView(pointer: state.pointer, drawing: state.draw.active)
                    .zIndex(20_000)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipped()
            .onAppear { state.updateScreen(geo.size) }
            .onChange(of: geo.size) { newSize in state.updateScreen(newSize) }
        }
        .ignoresSafeArea()
        .tint(state.accent)
        .preferredColorScheme(state.theme.light ? .light : .dark)
    }
}

/// Barra de menus + Dock. Somem quando a janela da frente está em tela cheia
/// e reaparecem quando o cursor encosta na borda.
struct ChromeLayer: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject var pointer: PointerModel

    var body: some View {
        let p = pointer.position
        let showMenuBar = state.menuBarVisible(p)
        let showDock = state.dockVisible && !state.launchpadOpen
        return ZStack(alignment: .topLeading) {
            DockView(pointer: pointer)
                .frame(width: state.screenSize.width, height: state.screenSize.height, alignment: .topLeading)
                .offset(y: showDock ? 0 : M.dockReserve + 20)
                .opacity(showDock ? 1 : 0)
                .animation(.easeOut(duration: 0.18), value: showDock)
            MenuBarView()
                .place(state.menuBarFrame)
                .offset(y: showMenuBar ? 0 : -M.menuBar)
                .animation(.easeOut(duration: 0.15), value: showMenuBar)
        }
        .frame(width: state.screenSize.width, height: state.screenSize.height, alignment: .topLeading)
    }
}

// MARK: - Barra de menus

struct MenuBarView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject private var net = NetworkStatus.shared

    static let clockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "EEE d 'de' MMM   HH:mm"
        return f
    }()

    var body: some View {
        let bar = state.menuBarFrame
        let openID = state.popup?.source
        let light = state.theme.light
        let fg: Color = light ? Color(hex: 0x1D1D1F) : .white
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .background((light ? Color.white : Color.black).opacity(0.2))
                .frame(width: bar.width, height: bar.height)

            ForEach(state.menuBarPlaced()) { placed in
                let isOpen = openID == "menubar:\(placed.item.id)"
                Group {
                    if placed.item.id == "wf" {
                        Text("WF").font(.system(size: 14, weight: .black, design: .rounded))
                    } else {
                        Text(placed.item.title)
                            .font(Typo.f(13, placed.item.bold ? .bold : .regular))
                            .lineLimit(1)
                    }
                }
                .foregroundColor(fg)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 5).fill(fg.opacity(isOpen ? 0.2 : 0)))
                .place(placed.rect)
            }

            ForEach(state.spacesPlaced()) { placed in
                let on = placed.item == state.currentSpace
                Text("\(placed.item + 1)")
                    .font(Typo.f(11, .bold))
                    .foregroundColor(on ? .white : fg.opacity(0.7))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 5).fill(on ? state.accent : fg.opacity(0.12)))
                    .place(placed.rect)
            }

            TimelineView(.periodic(from: Date(), by: 20)) { context in
                ZStack(alignment: .topLeading) {
                    batteryView
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .place(state.batteryFrame)
                    Image(systemName: net.symbol)
                        .font(.system(size: 14, weight: .medium))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .place(state.networkIconFrame)
                    Image(systemName: "switch.2")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 5).fill(fg.opacity(state.panel == .control ? 0.2 : 0)))
                        .place(state.controlButtonFrame)
                    Text(Self.clockFormatter.string(from: context.date).capitalized)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .background(RoundedRectangle(cornerRadius: 5).fill(fg.opacity(state.panel == .notifications ? 0.2 : 0)))
                        .place(state.clockFrame)
                }
                .font(Typo.f(13, .medium))
                .foregroundColor(fg)
                .frame(width: bar.width, height: bar.height, alignment: .topLeading)
            }
        }
        .frame(width: bar.width, height: bar.height, alignment: .topLeading)
    }

    private var batteryView: some View {
        let level = UIDevice.current.batteryLevel
        let charging = UIDevice.current.batteryState == .charging || UIDevice.current.batteryState == .full
        let symbol: String
        if charging { symbol = "battery.100.bolt" }
        else if level < 0 || level > 0.75 { symbol = "battery.100" }
        else if level > 0.5 { symbol = "battery.75" }
        else if level > 0.25 { symbol = "battery.50" }
        else if level > 0.1 { symbol = "battery.25" }
        else { symbol = "battery.0" }
        return HStack(spacing: 5) {
            if level >= 0 { Text("\(Int(level * 100))%").font(Typo.f(12)) }
            Image(systemName: symbol).font(.system(size: 15))
        }
    }
}

/// Menu suspenso (da barra de menus ou do clique direito).
struct PopupMenuView: View {
    @EnvironmentObject var state: DesktopState
    let menu: PopupMenu
    @ObservedObject var pointer: PointerModel

    var body: some View {
        let frame = state.popupFrame(menu)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let fg: Color = state.theme.light ? Color(hex: 0x1D1D1F) : .white
        return ZStack(alignment: .topLeading) {
            shape.fill(.regularMaterial)
                .overlay(shape.strokeBorder(fg.opacity(0.15), lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.4), radius: 20, y: 10)
                .place(frame)
            ForEach(state.popupEntries(menu)) { placed in
                if placed.item.isSeparator {
                    Rectangle()
                        .fill(fg.opacity(0.15))
                        .frame(height: 1)
                        .padding(.horizontal, 6)
                        .place(placed.rect)
                } else {
                    let hovered = placed.item.enabled && placed.rect.contains(pointer.position)
                    HStack(spacing: 8) {
                        Image(systemName: placed.item.checked ? "checkmark" : (placed.item.symbol.isEmpty ? "circle" : placed.item.symbol))
                            .font(.system(size: 12, weight: placed.item.checked ? .bold : .regular))
                            .opacity(placed.item.symbol.isEmpty && !placed.item.checked ? 0 : 1)
                            .frame(width: 18)
                        Text(placed.item.title).font(Typo.f(13)).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .foregroundColor(hovered ? .white : fg.opacity(placed.item.enabled ? 1 : 0.35))
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 5).fill(hovered ? state.accent : Color.clear))
                    .place(placed.rect)
                }
            }
        }
        .frame(width: state.screenSize.width, height: state.screenSize.height, alignment: .topLeading)
    }
}

// MARK: - Dock

struct DockView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject var pointer: PointerModel

    var body: some View {
        let d = state.dockFrame
        let items = state.dockPlaced()
        let p = pointer.position
        let near = state.popup == nil && p.y > d.minY - 30 && p.x > d.minX - 40 && p.x < d.maxX + 40
        let hovered = near ? items.first(where: { $0.item != .separator && $0.rect.insetBy(dx: -M.dockSpacing / 2, dy: -M.dockPad).contains(p) }) : nil
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let theme = state.theme

        return ZStack(alignment: .topLeading) {
            shape.fill(.ultraThinMaterial)
                .overlay(shape.strokeBorder(theme.neon ? state.accent.opacity(0.8) : Color.white.opacity(0.18),
                                            lineWidth: theme.neon ? 1.5 : 0.5))
                .shadow(color: theme.neon ? state.accent.opacity(0.5) : Color.black.opacity(0.3),
                        radius: theme.flat ? 4 : 20, y: theme.flat ? 2 : 8)
                .place(d)

            ForEach(items) { placed in
                let r = placed.rect
                let scale = magnification(for: r, pointer: p, near: near)
                switch placed.item {
                case .separator:
                    Rectangle().fill(Color.white.opacity(0.25)).place(r)
                case .launchpad:
                    LaunchpadIcon(size: M.dockIcon)
                        .scaleEffect(scale, anchor: .bottom)
                        .place(r)
                case .app(let id):
                    if let a = state.app(id) {
                        AppIconView(app: a, size: M.dockIcon)
                            .scaleEffect(scale, anchor: .bottom)
                            .place(r)
                        if state.isRunning(id) {
                            Circle()
                                .fill(Color.white.opacity(0.85))
                                .place(CGRect(x: r.midX - 2, y: d.maxY - 7, width: 4, height: 4))
                        }
                    }
                }
            }

            if let h = hovered {
                Text(dockLabel(h.item))
                    .font(Typo.f(13, .medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.regularMaterial))
                    .fixedSize()
                    .frame(width: 260, height: 28)
                    .offset(x: h.rect.midX - 130, y: d.minY - M.dockIcon * 0.6 - 30)
            }
        }
    }

    private func magnification(for r: CGRect, pointer p: CGPoint, near: Bool) -> CGFloat {
        guard near else { return 1 }
        let distance = abs(p.x - r.midX)
        return 1 + 0.55 * max(0, 1 - distance / 150)
    }

    private func dockLabel(_ item: DockItem) -> String {
        switch item {
        case .launchpad: return "Launchpad"
        case .app(let id):
            guard let a = state.app(id) else { return "" }
            switch a.kind {
            case .native: return "\(a.name) (iPhone)"
            case .shortcut: return "Atalho: \(a.name)"
            default: return a.name
            }
        case .separator: return ""
        }
    }
}

// MARK: - Launchpad

struct LaunchpadView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject var pointer: PointerModel

    var body: some View {
        let sections = state.launchpadSections()
        let items = state.launchpadPlaced()
        let originX = (state.screenSize.width - CGFloat(M.launchColumns) * M.launchCell.width) / 2
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(.ultraThinMaterial)
            Color.black.opacity(0.3)
            ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                Text(section.title)
                    .font(Typo.f(15, .semibold))
                    .foregroundColor(Color.white.opacity(0.75))
                    .frame(width: 400, height: 24, alignment: .leading)
                    .offset(x: originX + 30, y: section.y)
            }
            ForEach(items) { placed in
                let hovered = placed.rect.insetBy(dx: 16, dy: 8).contains(pointer.position)
                VStack(spacing: 8) {
                    AppIconView(app: placed.item, size: M.launchIcon)
                        .scaleEffect(hovered ? 1.07 : 1)
                    Text(placed.item.name)
                        .font(Typo.f(12, .medium))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .shadow(color: Color.black.opacity(0.5), radius: 2, y: 1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .place(placed.rect)
            }
        }
    }
}

// MARK: - Janela

struct WebContainer: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct WindowView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject var model: WindowModel
    let isActive: Bool
    let pointer: PointerModel
    let spaceOffset: CGFloat
    @State private var appeared = false

    var body: some View {
        let f = model.frame
        let theme = state.theme
        let radius: CGFloat = model.isFullScreen ? 0 : (theme.flat ? 8 : 12)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let border: Color = theme.neon && isActive ? state.accent : (theme.light ? Color.black.opacity(0.15) : Color.white.opacity(0.16))
        let glow: Color = theme.neon && isActive ? state.accent.opacity(0.55) : Color.black.opacity(isActive ? 0.5 : 0.28)
        return VStack(spacing: 0) {
            TitleBarView(model: model, isActive: isActive, pointer: pointer)
                .frame(height: M.titleBar)
            if model.showsTabBar {
                TabBarView(model: model, pointer: pointer)
                    .frame(height: M.tabBar)
            }
            WebContainer(webView: model.webView)
                .id(ObjectIdentifier(model.webView))
                .background(Color.white)
        }
        .frame(width: f.width, height: f.height)
        .background(Color(hex: theme.windowBackground))
        .clipShape(shape)
        .overlay(shape.strokeBorder(model.isFullScreen ? Color.clear : border, lineWidth: theme.neon ? 1.5 : 0.5))
        .shadow(color: theme.flat ? Color.black.opacity(0.12) : glow,
                radius: theme.flat ? 6 : (isActive ? 30 : 16), y: theme.flat ? 2 : (isActive ? 14 : 8))
        .scaleEffect(model.isMinimized ? 0.2 : (appeared ? 1 : 0.94), anchor: model.isMinimized ? .bottom : .center)
        .opacity(model.isMinimized || spaceOffset != 0 ? 0 : (appeared ? 1 : 0))
        .offset(x: f.minX + spaceOffset, y: f.minY)
        .onAppear {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { appeared = true }
        }
    }
}

struct TitleBarView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject var model: WindowModel
    let isActive: Bool
    let pointer: PointerModel

    var body: some View {
        let f = model.frame
        let origin = CGPoint(x: f.minX, y: f.minY)
        func local(_ r: CGRect) -> CGRect { r.offsetBy(dx: -origin.x, dy: -origin.y) }
        let theme = state.theme
        let fg: Color = Color(hex: theme.text)

        return ZStack(alignment: .topLeading) {
            Group {
                if theme.glass {
                    Rectangle().fill(.ultraThinMaterial)
                } else {
                    Color(hex: isActive ? theme.titleActive : theme.titleInactive)
                }
            }
            .frame(width: f.width, height: M.titleBar)
            Rectangle()
                .fill(Color.black.opacity(theme.light ? 0.1 : 0.5))
                .place(CGRect(x: 0, y: M.titleBar - 1, width: f.width, height: 1))

            TrafficLights(frame: f, isActive: isActive, pointer: pointer)
                .place(local(WinGeo.lights(f)))

            navButton("chevron.left", enabled: model.canGoBack, fg: fg)
                .place(local(WinGeo.back(f)))
            navButton("chevron.right", enabled: model.canGoForward, fg: fg)
                .place(local(WinGeo.forward(f)))

            addressField(fg: fg)
                .place(local(state.addressRect(model)))

            Image(systemName: model.isLoading ? "xmark" : "arrow.clockwise")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(fg.opacity(0.7))
                .place(local(state.reloadRect(model)))

            if model.supportsTabs {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(fg.opacity(0.85))
                    .place(local(WinGeo.newTabButton(f)))
            }
        }
        .frame(width: f.width, height: M.titleBar, alignment: .topLeading)
    }

    private func navButton(_ symbol: String, enabled: Bool, fg: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(fg.opacity(enabled ? 0.85 : 0.25))
    }

    private func addressField(fg: Color) -> some View {
        let editing = model.isEditingAddress
        return HStack(spacing: 7) {
            if editing {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundColor(fg.opacity(0.5))
                HStack(spacing: 0) {
                    Text(model.addressText.isEmpty ? " " : model.addressText)
                        .truncationMode(.head)
                        .background(model.addressReplaceOnType ? state.accent.opacity(0.45) : Color.clear)
                    if !model.addressReplaceOnType {
                        Rectangle().fill(state.accent).frame(width: 2, height: 16)
                    }
                }
                Spacer(minLength: 30)
            } else {
                Spacer(minLength: 0)
                AppIconView(app: model.app, size: 16)
                Text(model.displayAddress)
                    .foregroundColor(fg.opacity(0.9))
                if !model.desktopMode {
                    Image(systemName: "iphone")
                        .font(.system(size: 11))
                        .foregroundColor(fg.opacity(0.5))
                }
                Spacer(minLength: 30)
            }
        }
        .font(Typo.f(13))
        .foregroundColor(fg)
        .lineLimit(1)
        .padding(.leading, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(fg.opacity(editing ? 0.14 : 0.08)))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(editing ? state.accent : Color.clear, lineWidth: 2)
        )
    }
}

/// Barra de abas do navegador (aparece quando há mais de uma aba).
struct TabBarView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject var model: WindowModel
    @ObservedObject var pointer: PointerModel

    var body: some View {
        let f = model.frame
        let theme = state.theme
        let fg: Color = Color(hex: theme.text)
        let count = model.tabs.count
        return ZStack(alignment: .topLeading) {
            Color(hex: theme.titleInactive)
                .frame(width: f.width, height: M.tabBar)
            ForEach(0..<count, id: \.self) { i in
                let r = WinGeo.tab(f, i, count)
                let local = r.offsetBy(dx: -f.minX, dy: -(f.minY + M.titleBar))
                let selected = i == model.selectedTab
                let hovered = r.contains(pointer.position)
                HStack(spacing: 6) {
                    Text(model.tabTitle(i))
                        .font(Typo.f(12, selected ? .semibold : .regular))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .opacity(hovered || selected ? 0.8 : 0)
                        .frame(width: 18, height: 18)
                }
                .foregroundColor(fg.opacity(selected ? 1 : 0.7))
                .padding(.leading, 10)
                .padding(.trailing, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 7).fill(selected ? Color(hex: theme.titleActive) : fg.opacity(hovered ? 0.06 : 0)))
                .place(local)
            }
        }
        .frame(width: f.width, height: M.tabBar, alignment: .topLeading)
    }
}

/// Botões vermelho, amarelo e verde. Os símbolos aparecem quando o cursor passa por cima.
struct TrafficLights: View {
    let frame: CGRect
    let isActive: Bool
    @ObservedObject var pointer: PointerModel

    var body: some View {
        let hovering = WinGeo.lights(frame).insetBy(dx: -4, dy: -4).contains(pointer.position)
        let colors: [UInt32] = [0xFF5F57, 0xFEBC2E, 0x28C840]
        let symbols = ["xmark", "minus", "arrow.up.left.and.arrow.down.right"]
        return HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                ZStack {
                    Circle()
                        .fill(isActive || hovering ? Color(hex: colors[i]) : Color(hex: 0x4D4D50))
                    if hovering {
                        Image(systemName: symbols[i])
                            .font(.system(size: 6.5, weight: .black))
                            .foregroundColor(Color.black.opacity(0.55))
                    }
                }
                .frame(width: 12, height: 12)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Ícones da Mesa

struct DesktopFileIcon: View {
    let url: URL
    let selected: Bool

    var body: some View {
        let isDir = FileService.isDirectory(url)
        let style = Self.style(for: url, isDir: isDir)
        return VStack(spacing: 5) {
            ZStack {
                if isDir {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 46))
                        .foregroundStyle(LinearGradient(colors: [Color(hex: 0x6CC4FF), Color(hex: 0x2E8FE8)],
                                                        startPoint: .top, endPoint: .bottom))
                } else {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white)
                        .frame(width: 40, height: 50)
                        .overlay(
                            Image(systemName: style.symbol)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundColor(Color(hex: style.color))
                        )
                        .overlay(alignment: .bottom) {
                            Text(url.pathExtension.uppercased())
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 3)
                                .background(RoundedRectangle(cornerRadius: 2).fill(Color(hex: style.color)))
                                .padding(.bottom, 4)
                                .opacity(url.pathExtension.isEmpty ? 0 : 1)
                        }
                        .shadow(color: Color.black.opacity(0.3), radius: 3, y: 1)
                }
            }
            .frame(width: 58, height: 52)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(selected ? 0.22 : 0)))

            Text(url.lastPathComponent)
                .font(Typo.f(11.5, .medium))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .truncationMode(.middle)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(RoundedRectangle(cornerRadius: 4).fill(selected ? Color.accentColor : Color.clear))
                .shadow(color: Color.black.opacity(selected ? 0 : 0.8), radius: 2, y: 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    static func style(for url: URL, isDir: Bool) -> (symbol: String, color: UInt32) {
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "gif", "heic", "webp", "bmp", "svg": return ("photo", 0x34C759)
        case "pdf": return ("doc.richtext", 0xFF3B30)
        case "doc", "docx", "pages", "rtf": return ("doc.text", 0x2B579A)
        case "xls", "xlsx", "numbers", "csv": return ("tablecells", 0x1D7044)
        case "ppt", "pptx", "key": return ("rectangle.on.rectangle", 0xD24726)
        case "mp3", "m4a", "wav", "aac", "aif", "aiff", "flac", "caf", "ogg": return ("music.note", 0xFA2D48)
        case "mp4", "mov", "m4v", "avi", "mkv": return ("film", 0x5856D6)
        case "zip": return ("archivebox", 0x8D6E63)
        case "txt", "md", "html", "htm", "json", "log": return ("text.alignleft", 0x636366)
        default: return ("doc", 0x8E8E93)
        }
    }
}

// MARK: - Desenho

struct DrawingCanvas: View {
    let strokes: [DrawModel.Stroke]

    var body: some View {
        Canvas { context, _ in
            for stroke in strokes {
                var path = Path()
                guard let first = stroke.points.first else { continue }
                path.move(to: first)
                if stroke.points.count == 1 {
                    path.addEllipse(in: CGRect(x: first.x - stroke.width / 2, y: first.y - stroke.width / 2,
                                               width: stroke.width, height: stroke.width))
                    context.fill(path, with: .color(Color(hex: stroke.color)))
                    continue
                }
                for p in stroke.points.dropFirst() { path.addLine(to: p) }
                context.stroke(path, with: .color(Color(hex: stroke.color)),
                               style: StrokeStyle(lineWidth: stroke.width, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

struct DrawingLayer: View {
    @ObservedObject var draw: DrawModel
    var body: some View {
        DrawingCanvas(strokes: draw.strokes)
    }
}

// MARK: - Avisos, ajuda e bloqueio

struct ToastView: View {
    let message: String
    var body: some View {
        Text(message)
            .font(Typo.f(14, .medium))
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(Capsule().fill(.regularMaterial))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.3), radius: 12, y: 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct HelpPanel: View {
    @EnvironmentObject var state: DesktopState

    private let gestures: [(String, String, String)] = [
        ("hand.point.up.left", "Deslizar um dedo", "Move o cursor"),
        ("hand.tap", "Tocar", "Clique (dois toques rápidos = abrir)"),
        ("hand.tap.fill", "Tocar com dois dedos", "Clique direito"),
        ("arrow.up.and.down", "Deslizar dois dedos", "Rolar a página"),
        ("hand.draw", "Tocar e arrastar / segurar / três dedos", "Arrastar janelas e widgets"),
        ("arrow.up.left.and.arrow.down.right", "Botão verde", "Tela cheia (cursor no topo mostra os menus)"),
        ("arrow.left.and.right", "Arrastar bordas ou cantos", "Redimensionar a janela"),
        ("rectangle.lefthalf.filled", "Arrastar até a borda", "Encaixar: metade, canto ou topo = ampliar"),
        ("switch.2", "Ícone ao lado do relógio", "Central de Controle (clique no relógio = notificações)"),
        ("gamecontroller", "Controle de jogo", "Analógico move o cursor, A clica, B volta, X = clique direito"),
    ]
    private let keys: [(String, String)] = [
        ("⌘T / ⌘W", "Nova aba / fechar aba"), ("⌘N", "Nova janela"), ("⌘L", "Barra de endereço"),
        ("⌘R", "Recarregar"), ("⌘Espaço", "Launchpad"), ("⌃← / ⌃→", "Mesa anterior / seguinte"),
        ("⌘C / ⌘V", "Copiar / colar"), ("⌘+ / ⌘−", "Zoom"), ("⌘F", "Tela cheia"), ("Esc", "Fechar menus"),
    ]

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text("WF")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .frame(width: 52, height: 52)
                        .background(RoundedRectangle(cornerRadius: 12).fill(state.accent))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("WF Desk").font(Typo.f(22, .bold))
                        Text("Gestos do touchpad e atalhos de teclado").font(Typo.f(14)).opacity(0.6)
                    }
                }
                Divider()
                HStack(alignment: .top, spacing: 28) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(0..<gestures.count, id: \.self) { i in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: gestures[i].0).frame(width: 24).foregroundColor(state.accent)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(gestures[i].1).font(Typo.f(13, .semibold))
                                    Text(gestures[i].2).font(Typo.f(12)).opacity(0.7)
                                }
                            }
                        }
                    }
                    .frame(width: 400, alignment: .leading)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Teclado físico").font(Typo.f(13, .bold)).opacity(0.7)
                        ForEach(0..<keys.count, id: \.self) { i in
                            HStack {
                                Text(keys[i].0).font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .frame(width: 110, alignment: .leading)
                                Text(keys[i].1).font(Typo.f(13)).opacity(0.8)
                            }
                        }
                    }
                }
                Text("Clique em qualquer lugar para fechar")
                    .font(Typo.f(12))
                    .opacity(0.45)
                    .padding(.top, 4)
            }
            .padding(28)
            .frame(width: 860)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.regularMaterial))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.4), radius: 30, y: 12)
        }
    }
}

struct LockScreenView: View {
    @EnvironmentObject var state: DesktopState

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "HH:mm"
        return f
    }()
    static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "EEEE, d 'de' MMMM"
        return f
    }()

    var body: some View {
        ZStack {
            WallpaperView(choice: state.wallpaper, photo: state.wallpaperImage)
                .blur(radius: 30)
            Color.black.opacity(0.35)
            TimelineView(.periodic(from: Date(), by: 15)) { context in
                VStack(spacing: 8) {
                    Text(Self.dateFormatter.string(from: context.date).capitalized)
                        .font(Typo.f(24, .semibold))
                    Text(Self.timeFormatter.string(from: context.date))
                        .font(.system(size: 120, weight: .bold, design: .rounded))
                    Spacer().frame(height: 60)
                    Image(systemName: "lock.fill").font(.system(size: 28))
                    Text("Desbloqueie no iPhone com Face ID ou código")
                        .font(Typo.f(17, .medium))
                        .opacity(0.8)
                }
                .foregroundColor(.white)
            }
        }
    }
}

// MARK: - Cursor

struct ArrowShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width / 17
        let h = r.height / 25
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addLine(to: CGPoint(x: 0, y: 22 * h))
        p.addLine(to: CGPoint(x: 5.5 * w, y: 17 * h))
        p.addLine(to: CGPoint(x: 9 * w, y: 25 * h))
        p.addLine(to: CGPoint(x: 12.5 * w, y: 23.5 * h))
        p.addLine(to: CGPoint(x: 9 * w, y: 16 * h))
        p.addLine(to: CGPoint(x: 16.5 * w, y: 16 * h))
        p.closeSubpath()
        return p
    }
}

struct CursorView: View {
    @ObservedObject var pointer: PointerModel
    let drawing: Bool

    var body: some View {
        Group {
            if drawing {
                Image(systemName: "pencil.tip")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.6), radius: 2)
                    .rotationEffect(.degrees(180))
                    .frame(width: 24, height: 24)
                    .offset(x: pointer.position.x - 2, y: pointer.position.y - 2)
            } else if pointer.shape != .arrow {
                Image(systemName: Self.symbol(pointer.shape))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.black)
                    .shadow(color: .white, radius: 0, x: 1, y: 0)
                    .shadow(color: .white, radius: 0, x: -1, y: 0)
                    .shadow(color: .white, radius: 0, x: 0, y: 1)
                    .shadow(color: .white, radius: 0, x: 0, y: -1)
                    .frame(width: 28, height: 28)
                    .offset(x: pointer.position.x - 14, y: pointer.position.y - 14)
            } else {
                ArrowShape()
                    .fill(Color.black)
                    .overlay(ArrowShape().stroke(Color.white, lineWidth: 1.6))
                    .frame(width: 17, height: 25)
                    .scaleEffect(pointer.pressed ? 0.85 : 1, anchor: .topLeading)
                    .shadow(color: Color.black.opacity(0.35), radius: 2, x: 0, y: 1.5)
                    .offset(x: pointer.position.x, y: pointer.position.y)
            }
        }
        .allowsHitTesting(false)
    }

    static func symbol(_ shape: CursorShape) -> String {
        switch shape {
        case .resizeH: return "arrow.left.and.right"
        case .resizeV: return "arrow.up.and.down"
        case .resizeNWSE: return "arrow.up.left.and.arrow.down.right"
        case .resizeNESW: return "arrow.up.right.and.arrow.down.left"
        case .arrow: return "cursorarrow"
        }
    }
}
