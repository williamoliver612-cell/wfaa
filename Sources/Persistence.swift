import Foundation
import CoreGraphics

struct WindowSnapshot: Codable {
    var appID: String
    var url: String?
    var frame: CGRect
    var restoreFrame: CGRect
    var maximized: Bool
    var minimized: Bool
    var fullScreen: Bool = false
    var desktopMode: Bool? = nil
    var space: Int = 0
    /// Endereços das abas (navegador).
    var tabs: [String] = []
    var selectedTab: Int = 0

    init(appID: String, url: String?, frame: CGRect, restoreFrame: CGRect, maximized: Bool,
         minimized: Bool, fullScreen: Bool, desktopMode: Bool?, space: Int, tabs: [String], selectedTab: Int) {
        self.appID = appID
        self.url = url
        self.frame = frame
        self.restoreFrame = restoreFrame
        self.maximized = maximized
        self.minimized = minimized
        self.fullScreen = fullScreen
        self.desktopMode = desktopMode
        self.space = space
        self.tabs = tabs
        self.selectedTab = selectedTab
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        appID = try c.decode(String.self, forKey: .appID)
        url = try c.decodeIfPresent(String.self, forKey: .url)
        frame = try c.decode(CGRect.self, forKey: .frame)
        restoreFrame = try c.decodeIfPresent(CGRect.self, forKey: .restoreFrame) ?? frame
        maximized = try c.decodeIfPresent(Bool.self, forKey: .maximized) ?? false
        minimized = try c.decodeIfPresent(Bool.self, forKey: .minimized) ?? false
        fullScreen = try c.decodeIfPresent(Bool.self, forKey: .fullScreen) ?? false
        desktopMode = try c.decodeIfPresent(Bool.self, forKey: .desktopMode)
        space = try c.decodeIfPresent(Int.self, forKey: .space) ?? 0
        tabs = try c.decodeIfPresent([String].self, forKey: .tabs) ?? []
        selectedTab = try c.decodeIfPresent(Int.self, forKey: .selectedTab) ?? 0
    }
}

/// Tudo o que é salvo e restaurado a cada abertura.
struct SessionSnapshot: Codable {
    var wallpaper: WallpaperChoice = .preset("aurora")
    var widgets: [WidgetItem] = []
    var pinned: [String] = AppCatalog.defaultDock
    var customApps: [CustomAppData] = []
    var cursorSpeed: Double = 1.0
    var weatherCity: String = "São Paulo"
    var windows: [WindowSnapshot] = []   // da janela de trás para a da frente
    var lockEnabled: Bool = false
    var theme: String = "escuro"
    var accentHex: UInt32 = 0x0A84FF
    var fontChoice: String = "system"
    var currentSpace: Int = 0

    init() {}

    // Campos ausentes (versões antigas) usam o valor padrão em vez de apagar a sessão.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SessionSnapshot()
        wallpaper = (try? c.decodeIfPresent(WallpaperChoice.self, forKey: .wallpaper)) ?? d.wallpaper
        widgets = (try? c.decodeIfPresent([WidgetItem].self, forKey: .widgets)) ?? d.widgets
        pinned = (try? c.decodeIfPresent([String].self, forKey: .pinned)) ?? d.pinned
        customApps = (try? c.decodeIfPresent([CustomAppData].self, forKey: .customApps)) ?? d.customApps
        cursorSpeed = (try? c.decodeIfPresent(Double.self, forKey: .cursorSpeed)) ?? d.cursorSpeed
        weatherCity = (try? c.decodeIfPresent(String.self, forKey: .weatherCity)) ?? d.weatherCity
        windows = (try? c.decodeIfPresent([WindowSnapshot].self, forKey: .windows)) ?? d.windows
        lockEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .lockEnabled)) ?? d.lockEnabled
        theme = (try? c.decodeIfPresent(String.self, forKey: .theme)) ?? d.theme
        accentHex = (try? c.decodeIfPresent(UInt32.self, forKey: .accentHex)) ?? d.accentHex
        fontChoice = (try? c.decodeIfPresent(String.self, forKey: .fontChoice)) ?? d.fontChoice
        currentSpace = (try? c.decodeIfPresent(Int.self, forKey: .currentSpace)) ?? d.currentSpace
    }
}

enum SessionStore {
    static var folder: URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WFDesk", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    static var sessionURL: URL { folder.appendingPathComponent("session.json") }
    static var wallpaperURL: URL { folder.appendingPathComponent("wallpaper.jpg") }

    static func load() -> SessionSnapshot? {
        guard let data = try? Data(contentsOf: sessionURL) else { return nil }
        return try? JSONDecoder().decode(SessionSnapshot.self, from: data)
    }
}
