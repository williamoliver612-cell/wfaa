import SwiftUI
import CoreText
import CoreGraphics

/// Tema visual da interface (barra de título, janelas, menus).
struct ThemeStyle: Identifiable {
    let id: String
    let name: String
    let light: Bool
    let titleActive: UInt32
    let titleInactive: UInt32
    let windowBackground: UInt32
    let text: UInt32
    /// Barra de título translúcida (efeito vidro).
    let glass: Bool
    /// Bordas brilhantes na cor de destaque.
    let neon: Bool
    /// Sem sombras e com bordas finas.
    let flat: Bool
}

enum Themes {
    static let all: [ThemeStyle] = [
        ThemeStyle(id: "escuro", name: "Escuro", light: false, titleActive: 0x2C2C2E, titleInactive: 0x232325,
                   windowBackground: 0x1E1E1E, text: 0xFFFFFF, glass: false, neon: false, flat: false),
        ThemeStyle(id: "claro", name: "Claro", light: true, titleActive: 0xE8E8EA, titleInactive: 0xF3F3F5,
                   windowBackground: 0xFFFFFF, text: 0x1D1D1F, glass: false, neon: false, flat: false),
        ThemeStyle(id: "glass", name: "Liquid Glass", light: false, titleActive: 0x1C1C1E, titleInactive: 0x1C1C1E,
                   windowBackground: 0x101012, text: 0xFFFFFF, glass: true, neon: false, flat: false),
        ThemeStyle(id: "neon", name: "Neon", light: false, titleActive: 0x0D0D14, titleInactive: 0x0A0A10,
                   windowBackground: 0x07070B, text: 0xF5F5FF, glass: false, neon: true, flat: false),
        ThemeStyle(id: "minimal", name: "Minimal", light: true, titleActive: 0xFFFFFF, titleInactive: 0xFAFAFA,
                   windowBackground: 0xFFFFFF, text: 0x111111, glass: false, neon: false, flat: true),
    ]

    static func get(_ id: String) -> ThemeStyle {
        all.first(where: { $0.id == id }) ?? all[0]
    }
}

enum Accents {
    static let all: [(name: String, hex: UInt32)] = [
        ("Azul", 0x0A84FF), ("Roxo", 0xBF5AF2), ("Rosa", 0xFF375F), ("Vermelho", 0xFF453A),
        ("Laranja", 0xFF9F0A), ("Amarelo", 0xFFD60A), ("Verde", 0x30D158), ("Ciano", 0x64D2FF),
        ("Grafite", 0x8E8E93),
    ]
}

/// Fonte da interface: "system", "rounded", "serif", "mono" ou "custom:<NomePostScript>".
enum Typo {
    static func f(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let choice = DesktopState.shared.fontChoice
        switch choice {
        case "rounded": return .system(size: size, weight: weight, design: .rounded)
        case "serif": return .system(size: size, weight: weight, design: .serif)
        case "mono": return .system(size: size, weight: weight, design: .monospaced)
        default:
            if choice.hasPrefix("custom:") {
                return Font.custom(String(choice.dropFirst(7)), size: size).weight(weight)
            }
            return .system(size: size, weight: weight)
        }
    }

    static let builtIn: [(id: String, name: String)] = [
        ("system", "Sistema (SF Pro)"), ("rounded", "Arredondada"), ("serif", "Serifada"), ("mono", "Monoespaçada"),
    ]
}

/// Fontes importadas pelo usuário (.ttf / .otf).
enum FontStore {
    static var folder: URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WFDesk/Fonts", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Registra todas as fontes já importadas (chamado ao abrir o app).
    static func registerAll() {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files {
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
    }

    /// Lista (nome PostScript, nome do arquivo) das fontes importadas.
    static func installed() -> [(ps: String, file: String)] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { file in
            guard let name = postScriptName(file) else { return nil }
            return (name, file.deletingPathExtension().lastPathComponent)
        }
    }

    static func postScriptName(_ url: URL) -> String? {
        guard let provider = CGDataProvider(url: url as CFURL), let font = CGFont(provider),
              let name = font.postScriptName else { return nil }
        return name as String
    }

    /// Copia a fonte para o app, registra e devolve o nome PostScript.
    static func install(from source: URL) -> String? {
        let dest = folder.appendingPathComponent(source.lastPathComponent)
        try? FileManager.default.removeItem(at: dest)
        do {
            try FileManager.default.copyItem(at: source, to: dest)
        } catch {
            return nil
        }
        CTFontManagerRegisterFontsForURL(dest as CFURL, .process, nil)
        return postScriptName(dest)
    }
}
