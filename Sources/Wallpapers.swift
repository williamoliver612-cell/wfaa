import SwiftUI

enum WallpaperChoice: Codable, Equatable {
    case preset(String)
    case photo
}

struct WallpaperPreset: Identifiable {
    let id: String
    let name: String
    let colors: [UInt32]
    let glow: UInt32
}

enum Wallpapers {
    static let presets: [WallpaperPreset] = [
        WallpaperPreset(id: "aurora", name: "Aurora", colors: [0x0B1026, 0x1B2A6B, 0x3E1F7A], glow: 0x22D3EE),
        WallpaperPreset(id: "sunset", name: "Pôr do sol", colors: [0x2B1055, 0xD53369, 0xF8A65D], glow: 0xFFD27F),
        WallpaperPreset(id: "ocean", name: "Oceano", colors: [0x021B2E, 0x064E7A, 0x0EA5B7], glow: 0x7DD3FC),
        WallpaperPreset(id: "forest", name: "Floresta", colors: [0x0B1F17, 0x14532D, 0x3F8F5A], glow: 0xBEF264),
        WallpaperPreset(id: "graphite", name: "Grafite", colors: [0x0A0A0C, 0x1F2024, 0x3A3B41], glow: 0x9CA3AF),
        WallpaperPreset(id: "lavender", name: "Lavanda", colors: [0x2E1A47, 0x6D4C9F, 0xC9A7E8], glow: 0xF5D0FE),
    ]

    static func preset(_ id: String) -> WallpaperPreset {
        presets.first(where: { $0.id == id }) ?? presets[0]
    }
}

struct PresetWallpaperView: View {
    let preset: WallpaperPreset

    var body: some View {
        ZStack {
            LinearGradient(colors: preset.colors.map { Color(hex: $0) },
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color(hex: preset.glow).opacity(0.45), Color.clear],
                           center: UnitPoint(x: 0.78, y: 0.22), startRadius: 0, endRadius: 900)
            RadialGradient(colors: [Color(hex: preset.colors[1]).opacity(0.6), Color.clear],
                           center: UnitPoint(x: 0.15, y: 0.95), startRadius: 0, endRadius: 800)
        }
    }
}

struct WallpaperView: View {
    let choice: WallpaperChoice
    let photo: UIImage?

    var body: some View {
        GeometryReader { geo in
            switch choice {
            case .preset(let id):
                PresetWallpaperView(preset: Wallpapers.preset(id))
            case .photo:
                if let photo = photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                } else {
                    PresetWallpaperView(preset: Wallpapers.presets[0])
                }
            }
        }
    }
}
