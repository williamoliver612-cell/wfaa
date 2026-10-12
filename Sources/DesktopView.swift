import SwiftUI
import WebKit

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
                WallpaperView()
                    .frame(width: geo.size.width, height: geo.size.height)

                ForEach(Array(state.apps.enumerated()), id: \.element.id) { index, app in
                    DesktopIconView(app: app)
                        .place(state.iconFrame(index))
                }

                ForEach(state.windows) { window in
                    WindowView(model: window, isActive: state.isFront(window))
                        .zIndex(state.zIndex(of: window))
                }

                TaskbarView()
                    .place(state.taskbarFrame)
                    .zIndex(10_000)

                if state.startMenuOpen {
                    StartMenuView()
                        .place(state.startMenuFrame)
                        .zIndex(10_001)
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

struct WallpaperView: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x0F172A), Color(hex: 0x1E1B4B), Color(hex: 0x312E81)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color(hex: 0x7C3AED).opacity(0.35), Color.clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 900)
            Text("WF Desk")
                .font(.system(size: 120, weight: .black, design: .rounded))
                .foregroundColor(Color.white.opacity(0.05))
        }
    }
}

struct AppGlyph: View {
    let app: DeskApp
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            .fill(LinearGradient(colors: [app.color, app.color.opacity(0.75)], startPoint: .top, endPoint: .bottom))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: app.symbol)
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundColor(.white)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 4, y: 2)
    }
}

struct DesktopIconView: View {
    let app: DeskApp

    var body: some View {
        VStack(spacing: 6) {
            AppGlyph(app: app, size: 56)
            Text(app.name)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .shadow(color: Color.black.opacity(0.7), radius: 2, y: 1)
        }
        .padding(.top, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    var body: some View {
        let f = model.frame
        let radius: CGFloat = model.isMaximized ? 0 : 10
        return VStack(spacing: 0) {
            titleBar
            toolbar
            WebContainer(webView: model.webView)
                .background(Color.white)
        }
        .frame(width: f.width, height: f.height)
        .background(Color(hex: 0x1C1C22))
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(Color.white.opacity(isActive ? 0.28 : 0.10), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) {
            if !model.isMaximized {
                Image(systemName: "arrow.down.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Color.gray)
                    .frame(width: L.resize, height: L.resize)
            }
        }
        .shadow(color: Color.black.opacity(isActive ? 0.55 : 0.3), radius: isActive ? 24 : 12, y: 8)
        .offset(x: f.minX, y: f.minY)
        .opacity(model.isMinimized ? 0 : 1)
    }

    private var titleBar: some View {
        HStack(spacing: 0) {
            Image(systemName: model.app.symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(model.app.color)
                .frame(width: 38, height: L.titleBar)
            Text(model.title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Color.white.opacity(isActive ? 0.95 : 0.6))
                .lineLimit(1)
            Spacer(minLength: 8)
            control("minus")
            control(model.isMaximized ? "square.on.square" : "square")
            control("xmark")
        }
        .frame(height: L.titleBar)
        .background(Color(hex: isActive ? 0x26262E : 0x1E1E24))
    }

    private func control(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 12))
            .foregroundColor(.white)
            .frame(width: L.control, height: L.titleBar)
    }

    private var toolbar: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: 8)
            navButton("chevron.left", enabled: model.canGoBack)
            Color.clear.frame(width: 4)
            navButton("chevron.right", enabled: model.canGoForward)
            Color.clear.frame(width: 4)
            navButton(model.isLoading ? "xmark" : "arrow.clockwise", enabled: true)
            Color.clear.frame(width: 12)
            addressField
            Color.clear.frame(width: 12)
        }
        .frame(height: L.toolbar)
        .background(Color(hex: 0x1C1C22))
    }

    private func navButton(_ symbol: String, enabled: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(Color.white.opacity(enabled ? 0.9 : 0.3))
            .frame(width: 32, height: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
    }

    private var addressField: some View {
        HStack(spacing: 6) {
            Image(systemName: model.isEditingAddress ? "magnifyingglass" : "lock.fill")
                .font(.system(size: 11))
                .foregroundColor(Color.white.opacity(0.5))
            if model.isEditingAddress {
                HStack(spacing: 0) {
                    Text(model.addressText.isEmpty ? " " : model.addressText)
                        .truncationMode(.head)
                        .background(model.addressReplaceOnType ? Color.accentColor.opacity(0.45) : Color.clear)
                    if !model.addressReplaceOnType {
                        Rectangle().fill(Color.white).frame(width: 2, height: 16)
                    }
                }
            } else {
                Text(model.displayAddress)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .foregroundColor(.white)
        .lineLimit(1)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .frame(height: 32)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(model.isEditingAddress ? 0.14 : 0.08)))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(model.isEditingAddress ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
    }
}

// MARK: - Barra de tarefas

struct TaskbarView: View {
    @EnvironmentObject var state: DesktopState

    var body: some View {
        let bar = state.taskbarFrame
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(Color(hex: 0x0B0B12).opacity(0.9))
                .overlay(alignment: .top) {
                    Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
                }
                .frame(width: bar.width, height: bar.height)

            StartButtonGlyph(open: state.startMenuOpen)
                .place(local(state.startButtonFrame, in: bar))

            ForEach(Array(state.windows.enumerated()), id: \.element.id) { index, window in
                TaskButton(model: window, active: state.isFront(window))
                    .place(local(state.taskButtonFrame(index), in: bar))
            }

            ClockView()
                .frame(width: 120, height: bar.height)
                .offset(x: bar.width - 136, y: 0)
        }
        .frame(width: bar.width, height: bar.height, alignment: .topLeading)
    }

    private func local(_ r: CGRect, in bar: CGRect) -> CGRect {
        r.offsetBy(dx: -bar.minX, dy: -bar.minY)
    }
}

struct StartButtonGlyph: View {
    let open: Bool
    var body: some View {
        Image(systemName: "square.grid.2x2.fill")
            .font(.system(size: 18, weight: .semibold))
            .foregroundColor(Color(hex: 0x60A5FA))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(open ? 0.2 : 0.06)))
    }
}

struct TaskButton: View {
    @ObservedObject var model: WindowModel
    let active: Bool

    var body: some View {
        HStack(spacing: 8) {
            AppGlyph(app: model.app, size: 24)
            Text(model.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white.opacity(active ? 0.16 : (model.isMinimized ? 0.03 : 0.08)))
        )
        .overlay(alignment: .bottom) {
            Capsule()
                .fill(active ? Color.accentColor : Color.white.opacity(0.4))
                .frame(width: active ? 40 : 16, height: 3)
        }
    }
}

struct ClockView: View {
    var body: some View {
        TimelineView(.periodic(from: Date(), by: 15)) { context in
            VStack(alignment: .trailing, spacing: 1) {
                Text(context.date, style: .time)
                    .font(.system(size: 13, weight: .semibold))
                Text(context.date, format: .dateTime.day().month(.twoDigits).year())
                    .font(.system(size: 11))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        }
    }
}

// MARK: - Menu Iniciar

struct StartMenuView: View {
    @EnvironmentObject var state: DesktopState

    var body: some View {
        let m = state.startMenuFrame
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(hex: 0x16161F).opacity(0.97))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
                .frame(width: m.width, height: m.height)

            Text("Aplicativos")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
                .offset(x: 30, y: 26)

            ForEach(Array(state.apps.enumerated()), id: \.element.id) { index, app in
                VStack(spacing: 8) {
                    AppGlyph(app: app, size: 48)
                    Text(app.name)
                        .font(.system(size: 12))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .place(local(state.startItemFrame(index)))
            }

            HStack(spacing: 8) {
                Image(systemName: "power")
                Text("Fechar todas as janelas")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08)))
            .place(local(state.startCloseAllFrame))
        }
        .frame(width: m.width, height: m.height, alignment: .topLeading)
        .shadow(color: Color.black.opacity(0.5), radius: 30, y: 10)
    }

    private func local(_ r: CGRect) -> CGRect {
        let m = state.startMenuFrame
        return r.offsetBy(dx: -m.minX, dy: -m.minY)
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
            .fill(Color.white)
            .overlay(ArrowShape().stroke(Color.black, lineWidth: 1.4))
            .frame(width: 17, height: 25)
            .scaleEffect(pointer.pressed ? 0.82 : 1, anchor: .topLeading)
            .shadow(color: Color.black.opacity(0.4), radius: 2, x: 1, y: 2)
            .offset(x: pointer.position.x, y: pointer.position.y)
            .allowsHitTesting(false)
    }
}
