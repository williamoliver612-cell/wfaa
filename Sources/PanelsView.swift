import SwiftUI
import CoreBluetooth

/// Central de Controle (clique no ícone ao lado do relógio).
struct ControlCenterView: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject private var net = NetworkStatus.shared
    @ObservedObject private var bt = BluetoothStatus.shared
    @ObservedObject private var volume = SystemVolume.shared
    @ObservedObject private var music = MusicService.shared

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let light = state.theme.light
        let fg: Color = light ? Color(hex: 0x1D1D1F) : .white
        return ZStack(alignment: .topLeading) {
            shape.fill(.regularMaterial)
                .overlay(shape.strokeBorder(fg.opacity(0.14), lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.35), radius: 24, y: 10)
                .frame(width: ControlGeo.size.width, height: ControlGeo.size.height)

            // Conectividade (status)
            VStack(alignment: .leading, spacing: 9) {
                statusRow(net.kind == .wifi ? "wifi" : "wifi.slash", "Wi‑Fi",
                          net.kind == .wifi ? "Conectado" : "Desligado", on: net.kind == .wifi)
                statusRow("antenna.radiowaves.left.and.right", "Dados móveis",
                          net.kind == .cellular ? "Em uso" : "—", on: net.kind == .cellular)
                statusRow("b.circle.fill", "Bluetooth", bt.label, on: bt.isOn)
                statusRow(net.kind == .none ? "exclamationmark.triangle.fill" : "globe", "Internet",
                          net.kind == .none ? "Sem conexão" : (net.lowData ? "Dados reduzidos" : "OK"),
                          on: net.kind != .none)
            }
            .padding(12)
            .frame(width: ControlGeo.connectivity.width, height: ControlGeo.connectivity.height, alignment: .topLeading)
            .background(tile(fg))
            .place(ControlGeo.connectivity)

            toggleTile(symbol: state.doNotDisturb ? "moon.fill" : "moon", title: "Não Perturbe",
                       subtitle: state.doNotDisturb ? "Ativado" : "Desativado", on: state.doNotDisturb, fg: fg)
                .place(ControlGeo.dnd)

            toggleTile(symbol: light ? "sun.max.fill" : "moon.stars.fill", title: "Aparência",
                       subtitle: light ? "Clara" : "Escura", on: !light, fg: fg)
                .place(ControlGeo.appearance)

            sliderBlock(title: "Tela do iPhone", symbol: "sun.max.fill", value: state.brightnessLevel, fg: fg)
                .place(ControlGeo.brightnessBlock)

            sliderBlock(title: "Som", symbol: volume.level < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        value: CGFloat(volume.level), fg: fg)
                .place(ControlGeo.volumeBlock)

            // Música
            HStack(spacing: 10) {
                Group {
                    if let art = music.artwork {
                        Image(uiImage: art).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        LinearGradient(colors: [Color(hex: 0xFA2D48), Color(hex: 0xA2133A)], startPoint: .top, endPoint: .bottom)
                            .overlay(Image(systemName: "music.note").foregroundColor(.white))
                    }
                }
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(music.title).font(Typo.f(13, .semibold)).lineLimit(1)
                    Text(music.artist).font(Typo.f(11)).opacity(0.65).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .foregroundColor(fg)
            .padding(.horizontal, 12)
            .padding(.trailing, 118)
            .frame(width: ControlGeo.mediaBlock.width, height: ControlGeo.mediaBlock.height)
            .background(tile(fg))
            .place(ControlGeo.mediaBlock)

            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i == 0 ? "backward.fill" : (i == 1 ? (music.playing ? "pause.fill" : "play.fill") : "forward.fill"))
                    .font(.system(size: i == 1 ? 20 : 15))
                    .foregroundColor(fg)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .place(ControlGeo.mediaButton(i))
            }

            ForEach(0..<4, id: \.self) { i in
                let items: [(String, String)] = [("lock.fill", "Bloquear"), ("pencil.tip", "Desenhar"),
                                                 ("menubar.dock.rectangle", "Mesa"), ("gearshape.fill", "Ajustes")]
                VStack(spacing: 4) {
                    Image(systemName: items[i].0).font(.system(size: 15, weight: .semibold))
                    Text(items[i].1).font(Typo.f(10, .medium))
                }
                .foregroundColor(fg)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(tile(fg))
                .place(ControlGeo.bottomButton(i))
            }
        }
        .frame(width: ControlGeo.size.width, height: ControlGeo.size.height, alignment: .topLeading)
        .onAppear { music.start() }
    }

    private func tile(_ fg: Color) -> some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(fg.opacity(0.08))
    }

    private func statusRow(_ symbol: String, _ title: String, _ value: String, on: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(on ? state.accent : Color.gray.opacity(0.5)))
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(Typo.f(12, .semibold)).lineLimit(1)
                Text(value).font(Typo.f(10)).opacity(0.6).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .foregroundColor(state.theme.light ? Color(hex: 0x1D1D1F) : .white)
    }

    private func toggleTile(symbol: String, title: String, subtitle: String, on: Bool, fg: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(on ? .white : fg)
                .frame(width: 34, height: 34)
                .background(Circle().fill(on ? state.accent : fg.opacity(0.12)))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Typo.f(12, .semibold)).lineLimit(1)
                Text(subtitle).font(Typo.f(10)).opacity(0.6)
            }
            Spacer(minLength: 0)
        }
        .foregroundColor(fg)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tile(fg))
    }

    private func sliderBlock(title: String, symbol: String, value: CGFloat, fg: Color) -> some View {
        let block = ControlGeo.brightnessBlock
        let track = ControlGeo.track(block)
        let localTrack = CGRect(x: track.minX - block.minX, y: track.minY - block.minY, width: track.width, height: track.height)
        let v = min(1, max(0, value))
        return ZStack(alignment: .topLeading) {
            tile(fg).frame(width: block.width, height: block.height)
            Text(title)
                .font(Typo.f(12, .semibold))
                .foregroundColor(fg)
                .offset(x: 14, y: 9)
            Capsule()
                .fill(fg.opacity(0.15))
                .place(localTrack)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white)
                    .frame(width: max(localTrack.height, localTrack.width * v))
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Color.gray)
                    .padding(.leading, 5)
            }
            .frame(width: localTrack.width, height: localTrack.height, alignment: .leading)
            .offset(x: localTrack.minX, y: localTrack.minY)
        }
        .frame(width: block.width, height: block.height, alignment: .topLeading)
    }
}

/// Central de Notificações (clique no relógio da barra de menus).
struct NotificationCenterView: View {
    @EnvironmentObject var state: DesktopState

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "HH:mm"
        return f
    }()

    var body: some View {
        let frame = state.notificationPanelFrame
        let w = frame.width
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let fg: Color = state.theme.light ? Color(hex: 0x1D1D1F) : .white
        let maxRows = max(0, Int((frame.height - NotifGeo.header) / (NotifGeo.row + NotifGeo.gap)))
        let list = Array(state.notifications.prefix(maxRows))
        return ZStack(alignment: .topLeading) {
            shape.fill(.regularMaterial)
                .overlay(shape.strokeBorder(fg.opacity(0.14), lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.35), radius: 24, y: 10)
                .frame(width: w, height: frame.height)

            Text("Notificações")
                .font(Typo.f(17, .bold))
                .foregroundColor(fg)
                .offset(x: 18, y: 15)

            if !state.notifications.isEmpty {
                Text("Limpar tudo")
                    .font(Typo.f(12, .medium))
                    .foregroundColor(fg)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Capsule().fill(fg.opacity(0.1)))
                    .place(NotifGeo.clearButton(w))
            }

            if list.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "bell.slash").font(.system(size: 26))
                    Text("Nenhuma notificação").font(Typo.f(13))
                    Text("Downloads, importações e avisos do WF Desk aparecem aqui.\nAs notificações dos outros apps continuam no iPhone.")
                        .font(Typo.f(11))
                        .multilineTextAlignment(.center)
                        .opacity(0.7)
                }
                .foregroundColor(fg.opacity(0.7))
                .frame(width: w - 40)
                .offset(x: 20, y: 110)
            }

            ForEach(0..<list.count, id: \.self) { i in
                let n = list[i]
                HStack(alignment: .top, spacing: 10) {
                    Text("WF")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .frame(width: 32, height: 32)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(state.accent))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("WF Desk").font(Typo.f(12, .semibold))
                            Spacer()
                            Text(Self.timeFormatter.string(from: n.date)).font(Typo.f(11)).opacity(0.55)
                        }
                        Text(n.text).font(Typo.f(12)).lineLimit(2).opacity(0.9)
                    }
                }
                .foregroundColor(fg)
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(fg.opacity(0.08)))
                .place(NotifGeo.rowRect(i, w))
            }
        }
        .frame(width: w, height: frame.height, alignment: .topLeading)
    }
}
