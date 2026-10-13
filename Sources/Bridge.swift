import Foundation
import WebKit
import UIKit

/// Comandos que as páginas internas (Arquivos, Editor, AudioWorkFlow) pedem ao app.
enum Bridge {
    static func handle(_ body: Any, window w: WindowModel) {
        guard let dict = body as? [String: Any],
              let id = (dict["id"] as? NSNumber)?.intValue,
              let cmd = dict["cmd"] as? String else { return }
        let args = dict["args"] as? [String: Any] ?? [:]
        let state = DesktopState.shared

        func str(_ key: String) -> String { (args[key] as? String) ?? "" }
        func strs(_ key: String) -> [String] { (args[key] as? [String]) ?? [] }
        func ok(_ data: Any = NSNull()) { w.reply(id, ok: true, data) }
        func fail(_ error: Error) { w.reply(id, ok: false, error.localizedDescription) }
        func run(_ work: () throws -> Any) {
            do { ok(try work()) } catch { fail(error) }
        }

        switch cmd {
        case "list":
            run {
                let path = str("path")
                let items = try (path == FileService.trashName ? FileService.listTrash() : FileService.list(path))
                return ["path": path, "items": items] as [String: Any]
            }
        case "search":
            let tag = str("tag")
            let found: [String: Any] = ["path": "", "items": FileService.search(query: str("query"), tag: tag.isEmpty ? nil : tag)]
            ok(found)
        case "mkdir":
            run { try FileService.makeFolder(in: str("path"), name: str("name")) }
        case "rename":
            run { try FileService.rename(str("path"), to: str("name")) }
        case "trash":
            run { try FileService.moveToTrash(strs("paths")); return true }
        case "emptyTrash":
            run { try FileService.emptyTrash(); return true }
        case "move", "copy":
            run { try FileService.transfer(strs("paths"), to: str("dest"), copy: cmd == "copy"); return true }
        case "tag":
            FileService.toggleTag(str("path"), str("tag"))
            ok(true)
        case "zip":
            let paths = strs("paths")
            let name = str("name")
            let dest = str("dest")
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let result = try FileService.zip(paths, name: name, in: dest)
                    DispatchQueue.main.async { ok(result) }
                } catch {
                    DispatchQueue.main.async { fail(error) }
                }
            }
        case "unzip":
            let path = str("path")
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let result = try FileService.unzip(path)
                    DispatchQueue.main.async { ok(result) }
                } catch {
                    DispatchQueue.main.async { fail(error) }
                }
            }
        case "open":
            if let u = FileService.url(str("path")) {
                state.openFile(u)
                ok(true)
            } else {
                fail(FileService.err("Arquivo não encontrado"))
            }
        case "import":
            state.requestImport.send(str("dest"))
            ok(true)
        case "share":
            let urls = strs("paths").compactMap { FileService.url($0) }
            state.requestShare.send(urls)
            ok(true)
        case "convert":
            FileService.convertAudio(str("path"), to: str("format")) { result in
                switch result {
                case .success(let path): ok(path)
                case .failure(let error): fail(error)
                }
            }
        case "album":
            run { try FileService.makeAlbum(name: str("name"), paths: strs("paths")) }
        case "audioList":
            ok(FileService.audioFiles())
        case "readText":
            run { try FileService.readText(str("path")) }
        case "writeText":
            run { try FileService.writeText(str("content"), to: str("path")) }
        case "exportPDF":
            let name = str("name").isEmpty ? "Documento" : str("name")
            w.webView.createPDF(configuration: WKPDFConfiguration()) { result in
                switch result {
                case .success(let data):
                    FileService.ensureFolders()
                    let dest = FileService.uniqueURL(FileService.root.appendingPathComponent("Documentos")
                        .appendingPathComponent(name + ".pdf"))
                    do {
                        try data.write(to: dest, options: .atomic)
                        ok(FileService.relative(dest))
                    } catch {
                        fail(error)
                    }
                case .failure(let error):
                    fail(error)
                }
            }
        case "exportImage":
            let name = str("name").isEmpty ? "Documento" : str("name")
            w.webView.takeSnapshot(with: nil) { image, error in
                guard let png = image?.pngData() else {
                    fail(error ?? FileService.err("Não foi possível gerar a imagem"))
                    return
                }
                FileService.ensureFolders()
                let dest = FileService.uniqueURL(FileService.root.appendingPathComponent("Imagens")
                    .appendingPathComponent(name + ".png"))
                do {
                    try png.write(to: dest, options: .atomic)
                    ok(FileService.relative(dest))
                } catch {
                    fail(error)
                }
            }
        case "toast":
            state.showToast(str("text"))
            ok(true)
        case "openApp":
            if let a = state.app(str("id")) { state.launch(a) }
            ok(true)
        default:
            fail(FileService.err("Comando desconhecido: \(cmd)"))
        }
    }
}
