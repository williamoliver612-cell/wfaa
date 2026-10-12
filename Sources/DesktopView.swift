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
            ZStack(alignment: .topLeading) {
                WallpaperView(choice: state.wallpaper, photo: state.wallpaperImage)
                    .frame(width: geo.size.width, height: geo.size.height)

                ForEach(state.widgets) { item in
                    WidgetView(item: item, editing: state.keyboardTarget == .note(item.id))
                        .place(state.widgetFrame(item))
                }

                ForEach(state.windows) { window in
                    WindowView(model: window, isActive: state.isFront(window), pointer: state.pointer)
                        .zIndex(state.zIndex(of: window))
                }

                DockView(pointer: state.pointer)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                    .opacity(state.launchpadOpen ? 0 : 1)
                    .zIndex(9_000)

                MenuBarView()
                    .place(state.menuBarFrame)
                    .zIndex(9_500)

                if state.systemMenuOpen {
                    SystemMenuView(pointer: state.pointer)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                        .zIndex(9_600)
                }

                if state.launchpadOpen {
                    LaunchpadView(pointer: state.pointer)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                        .transition(.opacity.combined(with: .scale(scale: 1.04)))
                        .zIndex(9_800)
                }

                CursorView(pointer: state.pointer)
                    .zIndex(20_000)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipped()
            .onAppear { state.updateScreen(geo.size) }
            .onChange(of: geo.size) { newSize in state.updateScreen(newSize) }
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }
}

// MARK: - Barra de menus

struct MenuBarView: View {
    @EnvironmentObject var state: DesktopState

    static let clockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "EEE d 'de' MMM   HH:mm"
        return f
    }()

    var body: some View {
        HStack(spacing: 20) {
            Text("WF")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .frame(width: 38, height: 22)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(state.systemMenuOpen ? 0.25 : 0)))
            Text(state.frontWindow?.app.name ?? "WF Desk")
                .font(.system(size: 13, weight: .bold))
            Spacer()
            TimelineView(.periodic(from: Date(), by: 20)) { context in
                HStack(spacing: 18) {
                    batteryView
                    Image(systemName: "wifi")
                    Text(Self.clockFormatter.string(from: context.date).capitalized)
                }
            }
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundColor(.white)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .background(Color.black.opacity(0.2))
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
            if level >= 0 { Text("\(Int(level * 100))%").font(.system(size: 12)) }
            Image(systemName: symbol).font(.system(size: 15))
        }
    }
}

struct SystemMenuView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject var pointer: PointerModel

    var body: some View {
        let m = state.systemMenuFrame
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return ZStack(alignment: .topLeading) {
            shape.fill(.regularMaterial)
                .overlay(shape.strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.4), radius: 20, y: 10)
                .place(m)
            ForEach(state.systemMenuEntries()) { placed in
                if placed.item.isSeparator {
                    Rectangle()
                        .fill(Color.white.opacity(0.15))
                        .frame(height: 1)
                        .padding(.horizontal, 6)
                        .place(placed.rect)
                } else {
                    let hovered = placed.rect.contains(pointer.position)
                    HStack(spacing: 8) {
                        Image(systemName: placed.item.symbol).frame(width: 18)
                        Text(placed.item.title)
                        Spacer()
                    }
                    .font(.system(size: 13))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 5).fill(hovered ? Color.accentColor : Color.clear))
                    .place(placed.rect)
                }
            }
        }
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
        let near = p.y > d.minY - 30 && p.x > d.minX - 40 && p.x < d.maxX + 40
        let hovered = near ? items.first(where: { $0.item != .separator && $0.rect.insetBy(dx: -M.dockSpacing / 2, dy: -M.dockPad).contains(p) }) : nil
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

        return ZStack(alignment: .topLeading) {
            shape.fill(.ultraThinMaterial)
                .overlay(shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.3), radius: 20, y: 8)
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
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.regularMaterial))
                    .fixedSize()
                    .frame(width: 240, height: 28)
                    .offset(x: h.rect.midX - 120, y: d.minY - M.dockIcon * 0.6 - 30)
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
        case .app(let id): return state.app(id)?.name ?? ""
        case .separator: return ""
        }
    }
}

// MARK: - Launchpad

struct LaunchpadView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject var pointer: PointerModel

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(.ultraThinMaterial)
            Color.black.opacity(0.25)
            ForEach(state.launchpadPlaced()) { placed in
                let hovered = placed.rect.insetBy(dx: 20, dy: 10).contains(pointer.position)
                VStack(spacing: 10) {
                    AppIconView(app: placed.item, size: M.launchIcon)
                        .scaleEffect(hovered ? 1.06 : 1)
                    Text(placed.item.name)
                        .font(.system(size: 13, weight: .medium))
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
    @ObservedObject var model: WindowModel
    let isActive: Bool
    let pointer: PointerModel
    @State private var appeared = false

    var body: some View {
        let f = model.frame
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return VStack(spacing: 0) {
            TitleBarView(model: model, isActive: isActive, pointer: pointer)
                .frame(height: M.titleBar)
            WebContainer(webView: model.webView)
                .background(Color.white)
        }
        .frame(width: f.width, height: f.height)
        .background(Color(hex: 0x1E1E1E))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5))
        .overlay(alignment: .bottomTrailing) {
            if !model.isMaximized {
                Color.clear.frame(width: M.resize, height: M.resize)
            }
        }
        .shadow(color: Color.black.opacity(isActive ? 0.5 : 0.28), radius: isActive ? 30 : 16, y: isActive ? 14 : 8)
        .scaleEffect(model.isMinimized ? 0.2 : (appeared ? 1 : 0.94), anchor: model.isMinimized ? .bottom : .center)
        .opacity(model.isMinimized ? 0 : (appeared ? 1 : 0))
        .offset(x: f.minX, y: f.minY)
        .onAppear {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { appeared = true }
        }
    }
}

struct TitleBarView: View {
    @ObservedObject var model: WindowModel
    let isActive: Bool
    let pointer: PointerModel

    var body: some View {
        let f = model.frame
        let origin = CGPoint(x: f.minX, y: f.minY)
        func local(_ r: CGRect) -> CGRect { r.offsetBy(dx: -origin.x, dy: -origin.y) }

        return ZStack(alignment: .topLeading) {
            Color(hex: isActive ? 0x2C2C2E : 0x232325)
                .frame(width: f.width, height: M.titleBar)
            Rectangle()
                .fill(Color.black.opacity(0.5))
                .place(CGRect(x: 0, y: M.titleBar - 1, width: f.width, height: 1))

            TrafficLights(frame: f, isActive: isActive, pointer: pointer)
                .place(local(WinGeo.lights(f)))

            navButton("chevron.left", enabled: model.canGoBack)
                .place(local(WinGeo.back(f)))
            navButton("chevron.right", enabled: model.canGoForward)
                .place(local(WinGeo.forward(f)))

            addressField
                .place(local(WinGeo.address(f)))

            Image(systemName: model.isLoading ? "xmark" : "arrow.clockwise")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.7))
                .place(local(WinGeo.reload(f)))
        }
        .frame(width: f.width, height: M.titleBar, alignment: .topLeading)
    }

    private func navButton(_ symbol: String, enabled: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(Color.white.opacity(enabled ? 0.85 : 0.25))
    }

    private var addressField: some View {
        let editing = model.isEditingAddress
        return HStack(spacing: 7) {
            if editing {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundColor(Color.white.opacity(0.5))
                HStack(spacing: 0) {
                    Text(model.addressText.isEmpty ? " " : model.addressText)
                        .truncationMode(.head)
                        .background(model.addressReplaceOnType ? Color.accentColor.opacity(0.5) : Color.clear)
                    if !model.addressReplaceOnType {
                        Rectangle().fill(Color.accentColor).frame(width: 2, height: 16)
                    }
                }
                Spacer(minLength: 30)
            } else {
                Spacer(minLength: 0)
                AppIconView(app: model.app, size: 16)
                Text(model.displayAddress)
                    .foregroundColor(Color.white.opacity(0.9))
                Spacer(minLength: 30)
            }
        }
        .font(.system(size: 13))
        .foregroundColor(.white)
        .lineLimit(1)
        .padding(.leading, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(editing ? 0.14 : 0.08)))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(editing ? Color.accentColor : Color.clear, lineWidth: 2)
        )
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
        let symbols = ["xmark", "minus", "plus"]
        return HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                ZStack {
                    Circle()
                        .fill(isActive || hovering ? Color(hex: colors[i]) : Color(hex: 0x4D4D50))
                    if hovering {
                        Image(systemName: symbols[i])
                            .font(.system(size: 7, weight: .black))
                            .foregroundColor(Color.black.opacity(0.55))
                    }
                }
                .frame(width: 12, height: 12)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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

    var body: some View {
        ArrowShape()
            .fill(Color.black)
            .overlay(ArrowShape().stroke(Color.white, lineWidth: 1.6))
            .frame(width: 17, height: 25)
            .scaleEffect(pointer.pressed ? 0.85 : 1, anchor: .topLeading)
            .shadow(color: Color.black.opacity(0.35), radius: 2, x: 0, y: 1.5)
            .offset(x: pointer.position.x, y: pointer.position.y)
            .allowsHitTesting(false)
    }
}
