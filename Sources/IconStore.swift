import UIKit
import SwiftUI

/// Baixa e guarda em cache os ícones oficiais dos sites.
final class IconStore: ObservableObject {
    static let shared = IconStore()

    @Published private(set) var images: [String: UIImage] = [:]
    private var requested = Set<String>()
    private let folder: URL

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        folder = base.appendingPathComponent("AppIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func load(_ domain: String) {
        guard !domain.isEmpty, !requested.contains(domain) else { return }
        requested.insert(domain)

        let file = folder.appendingPathComponent(domain.replacingOccurrences(of: "/", with: "_") + ".png")
        if let data = try? Data(contentsOf: file), let image = UIImage(data: data) {
            DispatchQueue.main.async { self.images[domain] = image }
            return
        }

        var components = URLComponents(string: "https://www.google.com/s2/favicons")!
        components.queryItems = [
            URLQueryItem(name: "domain", value: domain),
            URLQueryItem(name: "sz", value: "256"),
        ]
        guard let url = components.url else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self, let data = data, let image = UIImage(data: data),
                  image.size.width >= 32 else { return }
            try? data.write(to: file, options: .atomic)
            DispatchQueue.main.async { self.images[domain] = image }
        }.resume()
    }
}

/// Ícone no formato dos apps do Mac: placa branca arredondada com o ícone oficial do site.
struct AppIconView: View {
    let app: DeskApp
    let size: CGFloat
    @ObservedObject private var store = IconStore.shared

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
        return ZStack {
            if let image = store.images[app.iconDomain] {
                shape.fill(Color.white)
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .padding(size * 0.15)
            } else {
                shape.fill(LinearGradient(colors: [app.tint, app.tint.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                Image(systemName: app.symbol)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.stroke(Color.black.opacity(0.1), lineWidth: 0.5))
        .overlay(alignment: .bottomTrailing) {
            if size >= 40, let badge = badgeSymbol {
                Image(systemName: badge)
                    .font(.system(size: size * 0.16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: size * 0.32, height: size * 0.32)
                    .background(Circle().fill(Color(hex: 0x1C1C1E)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.6), lineWidth: 1))
                    .offset(x: size * 0.06, y: size * 0.06)
            }
        }
        .shadow(color: Color.black.opacity(0.28), radius: size * 0.06, y: size * 0.03)
        .onAppear { store.load(app.iconDomain) }
    }

    /// Selo que indica app do iPhone ou atalho.
    private var badgeSymbol: String? {
        switch app.kind {
        case .native: return "iphone"
        case .shortcut: return "bolt.fill"
        default: return nil
        }
    }
}

/// Ícone do Launchpad.
struct LaunchpadIcon: View {
    let size: CGFloat
    private let colors: [UInt32] = [0xFF453A, 0xFF9F0A, 0xFFD60A, 0x30D158, 0x64D2FF, 0x0A84FF, 0x5E5CE6, 0xBF5AF2, 0xFF375F]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
        let cell = size * 0.17
        return ZStack {
            shape.fill(LinearGradient(colors: [Color(hex: 0x3A3A3C), Color(hex: 0x1C1C1E)], startPoint: .top, endPoint: .bottom))
            VStack(spacing: cell * 0.45) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: cell * 0.45) {
                        ForEach(0..<3, id: \.self) { col in
                            RoundedRectangle(cornerRadius: cell * 0.28, style: .continuous)
                                .fill(Color(hex: colors[row * 3 + col]))
                                .frame(width: cell, height: cell)
                        }
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .shadow(color: Color.black.opacity(0.28), radius: size * 0.06, y: size * 0.03)
    }
}
