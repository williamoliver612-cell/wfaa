import SwiftUI

/// Como o app abre no monitor.
/// - landscape: janela grande ocupando a área útil, versão desktop do site.
/// - portrait: janela em pé (formato celular), versão mobile do site.
enum AppOrientation: String, Codable {
    case landscape
    case portrait
}

/// Tipo de item que aparece no Dock / Launchpad.
enum AppKind: Equatable {
    /// Site aberto numa janela do WF Desk.
    case web
    /// Página interna do WF Desk (Calculadora, Jogos...), aberta numa janela.
    case page(String)
    /// App instalado no iPhone, aberto pelo endereço dele (ex.: whatsapp://).
    case native(String)
    /// Atalho do app Atalhos, executado pelo nome.
    case shortcut(String)

    var opensInWindow: Bool {
        switch self {
        case .web, .page: return true
        case .native, .shortcut: return false
        }
    }
}

enum AppCategory: String {
    case tools = "Ferramentas"
    case web = "Apps Web"
    case iphone = "Apps do iPhone"
    case shortcuts = "Atalhos"
}

struct DeskApp: Identifiable {
    let id: String
    let name: String
    let url: URL
    let orientation: AppOrientation
    /// Domínio usado para buscar o ícone oficial do site (vazio = ícone desenhado).
    let iconDomain: String
    /// Ícone desenhado (usado também enquanto o oficial carrega).
    let symbol: String
    let tint: Color
    var kind: AppKind = .web
    /// Tamanho fixo da janela (páginas internas como a Calculadora).
    var windowSize: CGSize? = nil
    /// Não aparece no Launchpad/Dock (ex.: visualizador de arquivos).
    var hidden: Bool = false

    var category: AppCategory {
        switch kind {
        case .web: return .web
        case .page: return .tools
        case .native: return .iphone
        case .shortcut: return .shortcuts
        }
    }
}

/// Item adicionado pelo usuário nos Ajustes (site, app do iPhone ou atalho).
struct CustomAppData: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    /// Endereço do site, endereço do app (ex.: nubank://) ou nome do atalho.
    var url: String
    var vertical: Bool
    /// "web", "native" ou "shortcut"
    var kind: String = "web"
    /// Site usado para buscar o ícone de apps do iPhone (opcional).
    var iconSite: String = ""

    init(id: String, name: String, url: String, vertical: Bool, kind: String = "web", iconSite: String = "") {
        self.id = id
        self.name = name
        self.url = url
        self.vertical = vertical
        self.kind = kind
        self.iconSite = iconSite
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        url = try c.decode(String.self, forKey: .url)
        vertical = try c.decodeIfPresent(Bool.self, forKey: .vertical) ?? false
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "web"
        iconSite = try c.decodeIfPresent(String.self, forKey: .iconSite) ?? ""
    }
}

enum AppCatalog {
    private static func web(_ id: String, _ name: String, _ url: String, icon: String? = nil,
                            symbol: String, tint: UInt32, _ orientation: AppOrientation = .landscape) -> DeskApp {
        let u = URL(string: url)!
        return DeskApp(id: id, name: name, url: u, orientation: orientation,
                       iconDomain: icon ?? (u.host ?? ""), symbol: symbol, tint: Color(hex: tint))
    }

    private static func native(_ id: String, _ name: String, _ scheme: String, icon: String = "",
                               symbol: String, tint: UInt32) -> DeskApp {
        DeskApp(id: id, name: name, url: URL(string: scheme)!, orientation: .portrait,
                iconDomain: icon, symbol: symbol, tint: Color(hex: tint), kind: .native(scheme))
    }

    private static func page(_ id: String, _ name: String, symbol: String, tint: UInt32,
                             size: CGSize? = nil, _ orientation: AppOrientation = .landscape, hidden: Bool = false) -> DeskApp {
        DeskApp(id: id, name: name, url: URL(string: "https://wfdesk.local/\(id)")!, orientation: orientation,
                iconDomain: "", symbol: symbol, tint: Color(hex: tint), kind: .page(id), windowSize: size, hidden: hidden)
    }

    /// Sites e páginas internas (abrem em janela).
    static let builtIn: [DeskApp] = [
        web("navegador", "Navegador", "https://www.google.com", icon: "google.com", symbol: "globe", tint: 0x3B82F6),
        web("youtube", "YouTube", "https://www.youtube.com", symbol: "play.rectangle.fill", tint: 0xFF0033),
        web("gmail", "Gmail", "https://mail.google.com", symbol: "envelope.fill", tint: 0xEA4335),
        web("drive", "Drive", "https://drive.google.com", symbol: "externaldrive.fill", tint: 0x1FA463),
        web("docs", "Docs", "https://docs.google.com", symbol: "doc.text.fill", tint: 0x4285F4),
        web("canva", "Canva", "https://www.canva.com", symbol: "paintpalette.fill", tint: 0x7D2AE8),
        web("capcut", "CapCut Online", "https://www.capcut.com/editor", symbol: "film.fill", tint: 0x111111),
        web("whatsapp", "WhatsApp Web", "https://web.whatsapp.com", symbol: "message.fill", tint: 0x25D366),
        web("meta", "Meta Business", "https://business.facebook.com", symbol: "chart.bar.fill", tint: 0x0866FF),
        web("ads", "Google Ads", "https://ads.google.com", symbol: "megaphone.fill", tint: 0xE8A600),
        web("meet", "Google Meet", "https://meet.google.com", symbol: "video.fill", tint: 0x00897B),
        web("zoom", "Zoom", "https://app.zoom.us/wc", icon: "zoom.us", symbol: "video.fill", tint: 0x0B5CFF),
        web("teams", "Teams", "https://teams.live.com", icon: "teams.microsoft.com", symbol: "person.3.fill", tint: 0x5B5FC7),
        web("chatgpt", "ChatGPT", "https://chatgpt.com", symbol: "bubble.left.and.bubble.right.fill", tint: 0x10A37F),
        web("aistudio", "AI Studio", "https://aistudio.google.com", symbol: "sparkles", tint: 0x4285F4),
        web("maps", "Maps", "https://www.google.com/maps", icon: "maps.google.com", symbol: "map.fill", tint: 0x34A853),
        web("openmaps", "OpenMaps", "https://www.openstreetmap.org", symbol: "map", tint: 0x7EBC6F),
        web("spotify", "Spotify", "https://open.spotify.com", symbol: "music.note", tint: 0x1DB954),
        web("instagram", "Instagram", "https://www.instagram.com", symbol: "camera.fill", tint: 0xE1306C, .portrait),
        web("tiktok", "TikTok", "https://www.tiktok.com", symbol: "play.circle.fill", tint: 0xFE2C55, .portrait),
        page("arquivos", "Arquivos", symbol: "folder.fill", tint: 0x1E90FF, size: CGSize(width: 1100, height: 680)),
        page("editor", "Editor de Texto", symbol: "doc.richtext.fill", tint: 0x3A5BD9, size: CGSize(width: 1000, height: 760)),
        page("audio", "AudioWorkFlow", symbol: "waveform", tint: 0xFA2D48, size: CGSize(width: 900, height: 640)),
        page("viewer", "Visualizador", symbol: "eye.fill", tint: 0x5AC8FA, hidden: true),
        page("calculadora", "Calculadora", symbol: "plusminus", tint: 0xFF9F0A, size: CGSize(width: 320, height: 540), .portrait),
        page("jogos", "DeskGames", symbol: "gamecontroller.fill", tint: 0x5E5CE6),
    ]

    /// Apps instalados no iPhone (abrem no próprio iPhone; o monitor espelha).
    static let iphoneApps: [DeskApp] = [
        native("ios-whatsapp", "WhatsApp", "whatsapp://", icon: "whatsapp.com", symbol: "message.fill", tint: 0x25D366),
        native("ios-instagram", "Instagram", "instagram://app", icon: "instagram.com", symbol: "camera.fill", tint: 0xE1306C),
        native("ios-youtube", "YouTube", "youtube://", icon: "youtube.com", symbol: "play.rectangle.fill", tint: 0xFF0033),
        native("ios-spotify", "Spotify", "spotify://", icon: "spotify.com", symbol: "music.note", tint: 0x1DB954),
        native("ios-facebook", "Facebook", "fb://", icon: "facebook.com", symbol: "person.2.fill", tint: 0x0866FF),
        native("ios-gmail", "Gmail", "googlegmail://", icon: "mail.google.com", symbol: "envelope.fill", tint: 0xEA4335),
        native("ios-googlemaps", "Google Maps", "comgooglemaps://", icon: "maps.google.com", symbol: "map.fill", tint: 0x34A853),
        native("ios-waze", "Waze", "waze://", icon: "waze.com", symbol: "car.fill", tint: 0x33CCFF),
        native("ios-uber", "Uber", "uber://", icon: "uber.com", symbol: "car.fill", tint: 0x000000),
        native("ios-netflix", "Netflix", "nflx://", icon: "netflix.com", symbol: "tv.fill", tint: 0xE50914),
        native("ios-telegram", "Telegram", "tg://", icon: "telegram.org", symbol: "paperplane.fill", tint: 0x229ED9),
        native("ios-safari", "Safari", "https://www.google.com", symbol: "safari", tint: 0x0A84FF),
        native("ios-photos", "Fotos", "photos-redirect://", symbol: "photo.fill", tint: 0xFF9F0A),
        native("ios-music", "Música", "music://", symbol: "music.note", tint: 0xFA2D48),
        native("ios-mail", "Mail", "message://", symbol: "envelope.fill", tint: 0x1E90FF),
        native("ios-calendar", "Calendário", "calshow://", symbol: "calendar", tint: 0xFF3B30),
        native("ios-notes", "Notas", "mobilenotes://", symbol: "note.text", tint: 0xE6B800),
        native("ios-files", "Arquivos", "shareddocuments://", symbol: "folder.fill", tint: 0x0A84FF),
        native("ios-podcasts", "Podcasts", "podcasts://", symbol: "mic.fill", tint: 0x9B59B6),
        native("ios-appstore", "App Store", "itms-apps://", symbol: "bag.fill", tint: 0x0A84FF),
        native("ios-shortcuts", "Atalhos", "shortcuts://", symbol: "square.stack.3d.up.fill", tint: 0x5E5CE6),
    ]

    /// Apps que aparecem no Dock na primeira abertura.
    static let defaultDock = ["navegador", "youtube", "gmail", "drive", "whatsapp", "instagram",
                              "canva", "chatgpt", "spotify", "arquivos", "calculadora"]

    /// Endereço que roda um atalho do app Atalhos e volta para o WF Desk no final.
    static func shortcutURL(_ name: String) -> URL? {
        var c = URLComponents()
        c.scheme = "shortcuts"
        c.host = "x-callback-url"
        c.path = "/run-shortcut"
        c.queryItems = [
            URLQueryItem(name: "name", value: name),
            URLQueryItem(name: "x-success", value: "wfdesk://"),
            URLQueryItem(name: "x-cancel", value: "wfdesk://"),
            URLQueryItem(name: "x-error", value: "wfdesk://"),
        ]
        return c.url
    }

    static func make(from custom: CustomAppData) -> DeskApp? {
        switch custom.kind {
        case "native":
            var scheme = custom.url.trimmingCharacters(in: .whitespaces)
            if !scheme.contains(":") { scheme += "://" }
            guard let url = URL(string: scheme) else { return nil }
            let iconHost = URL(string: custom.iconSite.hasPrefix("http") ? custom.iconSite : "https://" + custom.iconSite)?.host ?? ""
            return DeskApp(id: custom.id, name: custom.name, url: url, orientation: .portrait,
                           iconDomain: custom.iconSite.isEmpty ? "" : iconHost, symbol: "iphone",
                           tint: Color(hex: 0x636366), kind: .native(scheme))
        case "shortcut":
            guard let url = shortcutURL(custom.url) else { return nil }
            return DeskApp(id: custom.id, name: custom.name, url: url, orientation: .portrait,
                           iconDomain: "", symbol: "square.stack.3d.up.fill",
                           tint: Color(hex: 0x5E5CE6), kind: .shortcut(custom.url))
        default:
            guard let url = URL(string: custom.url), let host = url.host else { return nil }
            return DeskApp(id: custom.id, name: custom.name, url: url,
                           orientation: custom.vertical ? .portrait : .landscape,
                           iconDomain: host, symbol: "globe", tint: Color(hex: 0x64748B))
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
