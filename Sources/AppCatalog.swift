import SwiftUI

/// Como o app abre no monitor.
/// - landscape: janela grande ocupando a área útil, versão desktop do site.
/// - portrait: janela em pé (formato celular), versão mobile do site.
enum AppOrientation: String, Codable {
    case landscape
    case portrait
}

struct DeskApp: Identifiable {
    let id: String
    let name: String
    let url: URL
    let orientation: AppOrientation
    /// Domínio usado para buscar o ícone oficial do site.
    let iconDomain: String
    /// Ícone provisório enquanto o oficial carrega.
    let symbol: String
    let tint: Color
}

/// Site adicionado pelo usuário nos Ajustes.
struct CustomAppData: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var url: String
    var vertical: Bool
}

enum AppCatalog {
    private static func app(_ id: String, _ name: String, _ url: String, icon: String? = nil,
                            symbol: String, tint: UInt32, _ orientation: AppOrientation = .landscape) -> DeskApp {
        let u = URL(string: url)!
        return DeskApp(id: id, name: name, url: u, orientation: orientation,
                       iconDomain: icon ?? (u.host ?? ""), symbol: symbol, tint: Color(hex: tint))
    }

    static let builtIn: [DeskApp] = [
        app("navegador", "Navegador", "https://www.google.com", icon: "google.com", symbol: "globe", tint: 0x3B82F6),
        app("youtube", "YouTube", "https://www.youtube.com", symbol: "play.rectangle.fill", tint: 0xFF0033),
        app("gmail", "Gmail", "https://mail.google.com", symbol: "envelope.fill", tint: 0xEA4335),
        app("drive", "Drive", "https://drive.google.com", symbol: "externaldrive.fill", tint: 0x1FA463),
        app("docs", "Docs", "https://docs.google.com", symbol: "doc.text.fill", tint: 0x4285F4),
        app("canva", "Canva", "https://www.canva.com", symbol: "paintpalette.fill", tint: 0x7D2AE8),
        app("whatsapp", "WhatsApp", "https://web.whatsapp.com", symbol: "message.fill", tint: 0x25D366),
        app("meta", "Meta Business", "https://business.facebook.com", symbol: "chart.bar.fill", tint: 0x0866FF),
        app("ads", "Google Ads", "https://ads.google.com", symbol: "megaphone.fill", tint: 0xE8A600),
        app("maps", "Maps", "https://www.google.com/maps", icon: "maps.google.com", symbol: "map.fill", tint: 0x34A853),
        app("spotify", "Spotify", "https://open.spotify.com", symbol: "music.note", tint: 0x1DB954),
        app("instagram", "Instagram", "https://www.instagram.com", symbol: "camera.fill", tint: 0xE1306C, .portrait),
        app("tiktok", "TikTok", "https://www.tiktok.com", symbol: "play.circle.fill", tint: 0xFE2C55, .portrait),
    ]

    /// Apps que aparecem no Dock na primeira abertura.
    static let defaultDock = ["navegador", "youtube", "gmail", "drive", "whatsapp", "instagram", "canva", "spotify"]

    static func make(from custom: CustomAppData) -> DeskApp? {
        guard let url = URL(string: custom.url), let host = url.host else { return nil }
        return DeskApp(id: custom.id, name: custom.name, url: url,
                       orientation: custom.vertical ? .portrait : .landscape,
                       iconDomain: host, symbol: "globe", tint: Color(hex: 0x64748B))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
