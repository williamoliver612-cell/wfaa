import Foundation
import CoreGraphics

struct WindowSnapshot: Codable {
    var appID: String
    var url: String?
    var frame: CGRect
    var restoreFrame: CGRect
    var maximized: Bool
    var minimized: Bool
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
