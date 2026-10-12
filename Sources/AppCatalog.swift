import SwiftUI

/// Como o app abre no monitor.
/// - landscape: janela maximizada, versão desktop do site.
/// - portrait: janela em pé (formato celular), versão mobile do site.
enum AppOrientation {
    case landscape
    case portrait
}

struct DeskApp: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let color: Color
    let url: URL
    let orientation: AppOrientation
}

enum AppCatalog {
    private static func app(_ id: String, _ name: String, _ symbol: String, _ hex: UInt32,
                            _ url: String, _ orientation: AppOrientation = .landscape) -> DeskApp {
        DeskApp(id: id, name: name, symbol: symbol, color: Color(hex: hex),
                url: URL(string: url)!, orientation: orientation)
    }

    // Edite esta lista para adicionar/remover atalhos da área de trabalho e do menu Iniciar.
    static let all: [DeskApp] = [
        app("navegador", "Navegador", "globe", 0x3B82F6, "https://www.google.com"),
        app("youtube", "YouTube", "play.rectangle.fill", 0xFF0033, "https://www.youtube.com"),
        app("gmail", "Gmail", "envelope.fill", 0xEA4335, "https://mail.google.com"),
        app("drive", "Drive", "externaldrive.fill", 0x1FA463, "https://drive.google.com"),
        app("docs", "Docs", "doc.text.fill", 0x4285F4, "https://docs.google.com"),
        app("canva", "Canva", "paintpalette.fill", 0x7D2AE8, "https://www.canva.com"),
        app("whatsapp", "WhatsApp", "message.fill", 0x25D366, "https://web.whatsapp.com"),
        app("meta", "Meta Business", "chart.bar.fill", 0x0866FF, "https://business.facebook.com"),
        app("ads", "Google Ads", "megaphone.fill", 0xE8A600, "https://ads.google.com"),
        app("maps", "Maps", "map.fill", 0x34A853, "https://www.google.com/maps"),
        app("spotify", "Spotify", "music.note", 0x1DB954, "https://open.spotify.com"),
        app("instagram", "Instagram", "camera.fill", 0xE1306C, "https://www.instagram.com", .portrait),
        app("tiktok", "TikTok", "play.circle.fill", 0xFE2C55, "https://www.tiktok.com", .portrait),
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
