import Foundation
import AVFoundation
import Compression
import UniformTypeIdentifiers

/// Arquivos do WF Desk. Ficam na pasta do app, visível também no app Arquivos do iPhone
/// (No meu iPhone → WF Desk).
enum FileService {
    static let root: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.standardizedFileURL
    }()

    static let defaultFolders = ["Mesa", "Documentos", "Downloads", "Imagens", "Música", "Desenhos"]
    static let trashName = ".Lixeira"

    static var trash: URL { root.appendingPathComponent(trashName, isDirectory: true) }

    static func ensureFolders() {
        for name in defaultFolders + [trashName] {
            try? FileManager.default.createDirectory(at: root.appendingPathComponent(name, isDirectory: true),
                                                     withIntermediateDirectories: true)
        }
    }

    /// Caminho relativo → URL dentro da pasta do app (nunca fora dela).
    static func url(_ relative: String) -> URL? {
        let clean = relative.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let u = (clean.isEmpty ? root : root.appendingPathComponent(clean)).standardizedFileURL
        guard u.path == root.path || u.path.hasPrefix(root.path + "/") else { return nil }
        return u
    }

    static func relative(_ u: URL) -> String {
        let p = u.standardizedFileURL.path
        guard p.hasPrefix(root.path) else { return u.lastPathComponent }
        return String(p.dropFirst(root.path.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    static func isDirectory(_ u: URL) -> Bool {
        var dir: ObjCBool = false
        return FileManager.default.fileExists(atPath: u.path, isDirectory: &dir) && dir.boolValue
    }

    /// Nome livre: "foto.jpg" → "foto 2.jpg" se já existir.
    static func uniqueURL(_ u: URL) -> URL {
        guard FileManager.default.fileExists(atPath: u.path) else { return u }
        let folder = u.deletingLastPathComponent()
        let ext = u.pathExtension
        let base = u.deletingPathExtension().lastPathComponent
        var n = 2
        while true {
            let name = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
            let candidate = folder.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            n += 1
        }
    }

    // MARK: Etiquetas

    private static var tagsFile: URL { root.appendingPathComponent(".wftags.json") }

    static func loadTags() -> [String: [String]] {
        guard let data = try? Data(contentsOf: tagsFile),
              let dict = try? JSONDecoder().decode([String: [String]].self, from: data) else { return [:] }
        return dict
    }

    static func saveTags(_ tags: [String: [String]]) {
        if let data = try? JSONEncoder().encode(tags) { try? data.write(to: tagsFile, options: .atomic) }
    }

    static func toggleTag(_ relative: String, _ tag: String) {
        var tags = loadTags()
        var list = tags[relative] ?? []
        if let i = list.firstIndex(of: tag) { list.remove(at: i) } else { list.append(tag) }
        tags[relative] = list.isEmpty ? nil : list
        saveTags(tags)
    }

    private static func moveTags(from old: String, to new: String) {
        var tags = loadTags()
        var changed = false
        for (key, value) in tags where key == old || key.hasPrefix(old + "/") {
            tags[key] = nil
            tags[new + key.dropFirst(old.count)] = value
            changed = true
        }
        if changed { saveTags(tags) }
    }

    // MARK: Listagem

    static func info(_ u: URL, tags: [String: [String]]) -> [String: Any] {
        let values = try? u.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey])
        let dir = values?.isDirectory ?? false
        let rel = relative(u)
        return [
            "name": u.lastPathComponent,
            "path": rel,
            "dir": dir,
            "size": values?.fileSize ?? 0,
            "date": (values?.contentModificationDate ?? Date()).timeIntervalSince1970 * 1000,
            "ext": u.pathExtension.lowercased(),
            "tags": tags[rel] ?? [],
        ]
    }

    static func list(_ relativePath: String) throws -> [[String: Any]] {
        guard let folder = url(relativePath) else { throw err("Pasta inválida") }
        let tags = loadTags()
        let items = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles])
        let isTrash = relativePath == trashName
        return items
            .filter { isTrash || $0.lastPathComponent != trashName }
            .map { info($0, tags: tags) }
            .sorted {
                let d0 = ($0["dir"] as? Bool) ?? false
                let d1 = ($1["dir"] as? Bool) ?? false
                if d0 != d1 { return d0 }
                return (($0["name"] as? String) ?? "").localizedStandardCompare(($1["name"] as? String) ?? "") == .orderedAscending
            }
    }

    static func listTrash() throws -> [[String: Any]] {
        let tags = loadTags()
        let items = try FileManager.default.contentsOfDirectory(at: trash, includingPropertiesForKeys: nil, options: [])
        return items.map { info($0, tags: tags) }
    }

    /// Busca por nome (e/ou etiqueta) em todas as pastas.
    static func search(query: String, tag: String?) -> [[String: Any]] {
        let tags = loadTags()
        var results: [[String: Any]] = []
        let q = query.lowercased()
        guard let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey],
                                                     options: [.skipsHiddenFiles]) else { return [] }
        for case let u as URL in e {
            let rel = relative(u)
            let matchesName = q.isEmpty || u.lastPathComponent.lowercased().contains(q)
            let matchesTag = tag == nil || (tags[rel] ?? []).contains(tag!)
            if matchesName && matchesTag { results.append(info(u, tags: tags)) }
            if results.count >= 300 { break }
        }
        return results
    }

    static let audioExtensions: Set<String> = ["mp3", "m4a", "wav", "aac", "aif", "aiff", "caf", "flac", "ogg"]

    static func audioFiles() -> [[String: Any]] {
        let tags = loadTags()
        var results: [[String: Any]] = []
        guard let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil,
                                                     options: [.skipsHiddenFiles]) else { return [] }
        for case let u as URL in e where audioExtensions.contains(u.pathExtension.lowercased()) {
            results.append(info(u, tags: tags))
        }
        return results
    }

    // MARK: Operações

    static func err(_ message: String) -> NSError {
        NSError(domain: "WFDesk", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    static func makeFolder(in relativePath: String, name: String) throws -> String {
        guard let parent = url(relativePath) else { throw err("Pasta inválida") }
        let clean = name.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
        let dest = uniqueURL(parent.appendingPathComponent(clean.isEmpty ? "Nova Pasta" : clean, isDirectory: true))
        try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
        return relative(dest)
    }

    static func rename(_ relativePath: String, to name: String) throws -> String {
        guard let src = url(relativePath), src != root else { throw err("Item inválido") }
        let clean = name.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { throw err("Nome vazio") }
        let dest = src.deletingLastPathComponent().appendingPathComponent(clean)
        if dest.path == src.path { return relativePath }
        guard !FileManager.default.fileExists(atPath: dest.path) else { throw err("Já existe um item com esse nome") }
        try FileManager.default.moveItem(at: src, to: dest)
        moveTags(from: relativePath, to: relative(dest))
        return relative(dest)
    }

    static func moveToTrash(_ paths: [String]) throws {
        ensureFolders()
        for p in paths {
            guard let src = url(p), src != root, !src.path.hasPrefix(trash.path) else { continue }
            try FileManager.default.moveItem(at: src, to: uniqueURL(trash.appendingPathComponent(src.lastPathComponent)))
        }
    }

    static func emptyTrash() throws {
        let items = try FileManager.default.contentsOfDirectory(at: trash, includingPropertiesForKeys: nil, options: [])
        for item in items { try FileManager.default.removeItem(at: item) }
    }

    static func transfer(_ paths: [String], to destination: String, copy: Bool) throws {
        guard let folder = url(destination), isDirectory(folder) else { throw err("Destino inválido") }
        for p in paths {
            guard let src = url(p), src != root else { continue }
            if folder.path.hasPrefix(src.path + "/") || folder.path == src.path { continue }
            let dest = uniqueURL(folder.appendingPathComponent(src.lastPathComponent))
            if copy {
                try FileManager.default.copyItem(at: src, to: dest)
            } else {
                try FileManager.default.moveItem(at: src, to: dest)
                moveTags(from: p, to: relative(dest))
            }
        }
    }

    /// Copia arquivos de fora (ex.: do app Arquivos) para uma pasta do WF Desk.
    static func importFiles(_ urls: [URL], to destination: String) -> Int {
        guard let folder = url(destination) else { return 0 }
        var count = 0
        for u in urls {
            let access = u.startAccessingSecurityScopedResource()
            defer { if access { u.stopAccessingSecurityScopedResource() } }
            if (try? FileManager.default.copyItem(at: u, to: uniqueURL(folder.appendingPathComponent(u.lastPathComponent)))) != nil {
                count += 1
            }
        }
        return count
    }

    static func readText(_ relativePath: String) throws -> String {
        guard let u = url(relativePath) else { throw err("Arquivo inválido") }
        if let s = try? String(contentsOf: u, encoding: .utf8) { return s }
        return try String(contentsOf: u, encoding: .isoLatin1)
    }

    static func writeText(_ content: String, to relativePath: String) throws -> String {
        guard let u = url(relativePath) else { throw err("Caminho inválido") }
        try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try content.write(to: u, atomically: true, encoding: .utf8)
        return relative(u)
    }

    // MARK: Compactar / extrair

    /// Cria um .zip com os itens (usa o compactador do próprio iOS).
    static func zip(_ paths: [String], name: String, in destination: String) throws -> String {
        guard let folder = url(destination) else { throw err("Destino inválido") }
        let sources = paths.compactMap { url($0) }
        guard !sources.isEmpty else { throw err("Nada selecionado") }
        let base = name.trimmingCharacters(in: .whitespaces).isEmpty ? "Arquivo" : name
        let staging = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent(base, isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: staging.deletingLastPathComponent()) }
        for src in sources {
            try FileManager.default.copyItem(at: src, to: staging.appendingPathComponent(src.lastPathComponent))
        }

        var coordError: NSError?
        var copyError: Error?
        var result: URL?
        NSFileCoordinator().coordinate(readingItemAt: staging, options: [.forUploading], error: &coordError) { zipped in
            let dest = uniqueURL(folder.appendingPathComponent(base + ".zip"))
            do {
                try FileManager.default.copyItem(at: zipped, to: dest)
                result = dest
            } catch {
                copyError = error
            }
        }
        if let e = coordError { throw e }
        if let e = copyError { throw e }
        guard let r = result else { throw err("Não foi possível compactar") }
        return relative(r)
    }

    /// Extrai um .zip para uma pasta com o mesmo nome.
    static func unzip(_ relativePath: String) throws -> String {
        guard let zipURL = url(relativePath) else { throw err("Arquivo inválido") }
        let data = try Data(contentsOf: zipURL)
        let bytes = [UInt8](data)
        let count = bytes.count

        func u16(_ o: Int) -> Int { o + 1 < count ? Int(bytes[o]) | Int(bytes[o + 1]) << 8 : 0 }
        func u32(_ o: Int) -> Int { o + 3 < count ? u16(o) | u16(o + 2) << 16 : 0 }

        // Fim do diretório central
        var eocd = -1
        var i = count - 22
        let limit = max(0, count - 22 - 65_535)
        while i >= limit {
            if u32(i) == 0x0605_4b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw err("Arquivo .zip inválido") }
        let entries = u16(eocd + 10)
        var p = u32(eocd + 16)

        let destFolder = uniqueURL(zipURL.deletingPathExtension())
        try FileManager.default.createDirectory(at: destFolder, withIntermediateDirectories: true)

        for _ in 0..<entries {
            guard u32(p) == 0x0201_4b50 else { break }
            let method = u16(p + 10)
            let compSize = u32(p + 20)
            let size = u32(p + 24)
            let nameLen = u16(p + 28)
            let extraLen = u16(p + 30)
            let commentLen = u16(p + 32)
            let localOffset = u32(p + 42)
            let nameBytes = Array(bytes[(p + 46)..<min(count, p + 46 + nameLen)])
            let name = String(decoding: nameBytes, as: UTF8.self)
            p += 46 + nameLen + extraLen + commentLen

            if name.hasPrefix("__MACOSX") || name.contains("../") || name.hasPrefix("/") { continue }
            let target = destFolder.appendingPathComponent(name)
            if name.hasSuffix("/") {
                try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
                continue
            }
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)

            guard u32(localOffset) == 0x0403_4b50 else { continue }
            let start = localOffset + 30 + u16(localOffset + 26) + u16(localOffset + 28)
            guard start + compSize <= count else { throw err("Arquivo .zip corrompido") }
            let compressed = Array(bytes[start..<(start + compSize)])

            var output: Data
            if method == 0 {
                output = Data(compressed)
            } else if method == 8 {
                if size == 0 {
                    output = Data()
                } else {
                    var buffer = [UInt8](repeating: 0, count: size)
                    let written = compressed.withUnsafeBufferPointer { src -> Int in
                        buffer.withUnsafeMutableBufferPointer { dst -> Int in
                            compression_decode_buffer(dst.baseAddress!, size, src.baseAddress!, compSize, nil, COMPRESSION_ZLIB)
                        }
                    }
                    guard written == size else { throw err("Não foi possível extrair \(name)") }
                    output = Data(buffer)
                }
            } else {
                continue // método de compressão não suportado
            }
            try output.write(to: target, options: .atomic)
        }
        return relative(destFolder)
    }

    // MARK: Áudio

    static func convertAudio(_ relativePath: String, to format: String, completion: @escaping (Result<String, Error>) -> Void) {
        guard let src = FileService.url(relativePath) else { completion(.failure(FileService.err("Arquivo inválido"))); return }
        let base = src.deletingPathExtension().lastPathComponent
        let folder = src.deletingLastPathComponent()

        if format == "m4a" {
            let asset = AVURLAsset(url: src)
            guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
                completion(.failure(FileService.err("Formato não suportado")))
                return
            }
            let dest = FileService.uniqueURL(folder.appendingPathComponent(base + ".m4a"))
            export.outputURL = dest
            export.outputFileType = .m4a
            export.exportAsynchronously {
                DispatchQueue.main.async {
                    if export.status == .completed {
                        completion(.success(FileService.relative(dest)))
                    } else {
                        completion(.failure(export.error ?? FileService.err("Falha na conversão")))
                    }
                }
            }
            return
        }

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let input = try AVAudioFile(forReading: src)
                let format = input.processingFormat
                let settings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatLinearPCM,
                    AVSampleRateKey: format.sampleRate,
                    AVNumberOfChannelsKey: format.channelCount,
                    AVLinearPCMBitDepthKey: 16,
                    AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsBigEndianKey: false,
                ]
                let dest = FileService.uniqueURL(folder.appendingPathComponent(base + ".wav"))
                let output = try AVAudioFile(forWriting: dest, settings: settings,
                                             commonFormat: format.commonFormat, interleaved: format.isInterleaved)
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 32_768) else {
                    throw FileService.err("Sem memória para converter")
                }
                while input.framePosition < input.length {
                    try input.read(into: buffer)
                    if buffer.frameLength == 0 { break }
                    try output.write(from: buffer)
                }
                DispatchQueue.main.async { completion(.success(FileService.relative(dest))) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    /// Cria um álbum (pasta em Música) com cópias dos áudios escolhidos.
    static func makeAlbum(name: String, paths: [String]) throws -> String {
        ensureFolders()
        let folderRel = try makeFolder(in: "Música", name: name.isEmpty ? "Novo Álbum" : name)
        try transfer(paths, to: folderRel, copy: true)
        return folderRel
    }

    /// Tipo de abertura de um arquivo.
    enum OpenKind { case editor, viewer, archive }

    static let textExtensions: Set<String> = ["txt", "md", "markdown", "html", "htm", "json", "csv", "js", "css", "xml", "log"]

    static func openKind(_ u: URL) -> OpenKind {
        let ext = u.pathExtension.lowercased()
        if ext == "zip" { return .archive }
        if ["txt", "md", "markdown", "html", "htm", "log"].contains(ext) { return .editor }
        return .viewer
    }
}
