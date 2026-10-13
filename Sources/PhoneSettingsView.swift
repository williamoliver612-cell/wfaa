import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Ajustes no iPhone: papel de parede, widgets, Dock, apps, atalhos, segurança e backup.
struct PhoneSettingsView: View {
    @EnvironmentObject var state: DesktopState
    @Environment(\.dismiss) private var dismiss

    @State private var photoItem: PhotosPickerItem?
    @State private var newName = ""
    @State private var newAddress = ""
    @State private var newVertical = false
    @State private var nativeName = ""
    @State private var nativeScheme = ""
    @State private var nativeIconSite = ""
    @State private var shortcutName = ""
    @State private var shortcutLabel = ""
    @State private var confirmReset = false
    @State private var backupURL: URL?
    @State private var importing = false
    @State private var importingFont = false
    @State private var importMessage: String?
    @State private var fontsVersion = 0

    var body: some View {
        NavigationView {
            Form {
                Group {
                    spacesSection
                    appearanceSection
                    wallpaperSection
                }
                widgetsSection
                dockSection
                filesSection
                Group {
                    addSiteSection
                    addIPhoneAppSection
                    addShortcutSection
                    if !state.customApps.isEmpty { customItemsSection }
                }
                Group {
                    cursorSection
                    securitySection
                    backupSection
                }
                Section {
                    Button("Restaurar layout padrão", role: .destructive) { confirmReset = true }
                } footer: {
                    Text("Janelas abertas, papel de parede, widgets e Dock são salvos automaticamente e voltam como estavam na próxima abertura.")
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
            .confirmationDialog("Restaurar widgets, Dock e papel de parede?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Restaurar", role: .destructive) { state.resetLayout() }
            }
            .onChange(of: photoItem) { item in
                guard let item = item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        await MainActor.run { state.setWallpaperPhoto(data) }
                    }
                }
            }
            .fileImporter(isPresented: Binding(
                get: { importing || importingFont },
                set: { if !$0 { importing = false; importingFont = false } }
            ), allowedContentTypes: importingFont ? [.font] : [.json]) { result in
                let forFont = importingFont
                switch result {
                case .success(let url):
                    if forFont {
                        if state.installFont(from: url) {
                            fontsVersion += 1
                            importMessage = "Fonte instalada e aplicada à interface."
                        } else {
                            importMessage = "Não foi possível usar esta fonte (use .ttf ou .otf)."
                        }
                    } else {
                        let access = url.startAccessingSecurityScopedResource()
                        defer { if access { url.stopAccessingSecurityScopedResource() } }
                        if let data = try? Data(contentsOf: url), state.importBackup(data) {
                            importMessage = "Backup restaurado."
                        } else {
                            importMessage = "Este arquivo não é um backup do WF Desk."
                        }
                    }
                case .failure:
                    importMessage = "Não foi possível abrir o arquivo."
                }
            }
            .alert(importMessage ?? "", isPresented: Binding(
                get: { importMessage != nil },
                set: { if !$0 { importMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: Seções

    private var spacesSection: some View {
        Section {
            Picker("Mesa atual", selection: Binding(
                get: { state.currentSpace },
                set: { state.switchSpace(to: $0) }
            )) {
                ForEach(0..<M.spaceCount, id: \.self) { i in
                    Text("\(i + 1)").tag(i)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Mesas (Spaces)")
        } footer: {
            Text("Cada mesa tem suas próprias janelas. No monitor, clique nos números da barra de menus; com teclado, use ⌃← e ⌃→. Para mover uma janela, clique direito na barra de título.")
        }
    }

    private var appearanceSection: some View {
        Section {
            Picker("Tema", selection: $state.themeID) {
                ForEach(Themes.all) { theme in
                    Text(theme.name).tag(theme.id)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("Cor de destaque")
                HStack(spacing: 10) {
                    ForEach(0..<Accents.all.count, id: \.self) { i in
                        let hex = Accents.all[i].hex
                        Button {
                            state.accentHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 28, height: 28)
                                .overlay(Circle().strokeBorder(Color.white, lineWidth: state.accentHex == hex ? 3 : 0))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 4)
            Picker("Fonte", selection: $state.fontChoice) {
                ForEach(0..<Typo.builtIn.count, id: \.self) { i in
                    Text(Typo.builtIn[i].name).tag(Typo.builtIn[i].id)
                }
                let custom = FontStore.installed()
                ForEach(0..<custom.count, id: \.self) { i in
                    Text(custom[i].file).tag("custom:" + custom[i].ps)
                }
            }
            .id(fontsVersion)
            Button {
                importingFont = true
            } label: {
                Label("Importar fonte (.ttf / .otf)…", systemImage: "textformat")
            }
        } header: {
            Text("Aparência")
        } footer: {
            Text("Temas: Escuro, Claro, Liquid Glass, Neon e Minimal. A cor de destaque e a fonte valem para a barra de menus, menus, janelas e widgets.")
        }
    }

    private var filesSection: some View {
        Section {
            Button {
                dismiss()
                state.requestImport.send("Documentos")
            } label: {
                Label("Importar arquivos do iPhone para Documentos…", systemImage: "square.and.arrow.down")
            }
            Button {
                dismiss()
                if let a = state.app("arquivos") { state.launch(a) }
            } label: {
                Label("Abrir o Gestor de Arquivos no monitor", systemImage: "folder")
            }
        } header: {
            Text("Arquivos")
        } footer: {
            Text("Os arquivos do WF Desk também aparecem no app Arquivos do iPhone, em No meu iPhone › WF Desk. O que estiver na pasta Mesa aparece na área de trabalho.")
        }
    }

    private var wallpaperSection: some View {
        Section("Papel de parede") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Wallpapers.presets) { preset in
                        let selected = state.wallpaper == .preset(preset.id)
                        Button {
                            state.setWallpaperPreset(preset.id)
                        } label: {
                            VStack(spacing: 6) {
                                PresetWallpaperView(preset: preset)
                                    .frame(width: 100, height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(selected ? Color.accentColor : Color.white.opacity(0.15), lineWidth: selected ? 3 : 1)
                                    )
                                Text(preset.name).font(.caption)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
            }
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label(state.wallpaper == .photo ? "Trocar foto do papel de parede" : "Usar uma foto do iPhone",
                      systemImage: "photo.on.rectangle")
            }
        }
    }

    private var widgetsSection: some View {
        Section {
            ForEach(WidgetKind.allCases) { kind in
                HStack {
                    Label(kind.title, systemImage: kind.symbol)
                    Spacer()
                    Button("Adicionar") { state.addWidget(kind) }
                        .buttonStyle(.borderless)
                }
            }
            ForEach(state.widgets) { widget in
                HStack {
                    Text("• \(widget.kind.title) na área de trabalho")
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(role: .destructive) {
                        state.removeWidget(widget.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                }
            }
            Button("Organizar widgets") { state.arrangeWidgets() }
            TextField("Cidade do widget de clima", text: $state.weatherCity)
        } header: {
            Text("Widgets")
        } footer: {
            Text("No monitor: toque e arraste (ou segure e arraste) um widget para mudar de lugar. Clique direito no widget para removê-lo.")
        }
    }

    private var dockSection: some View {
        Section {
            ForEach([AppCategory.tools, .web, .iphone, .shortcuts], id: \.rawValue) { category in
                let list = state.visibleApps.filter { $0.category == category }
                if !list.isEmpty {
                    Text(category.rawValue)
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.secondary)
                    ForEach(list) { app in
                        Toggle(isOn: Binding(
                            get: { state.pinnedAppIDs.contains(app.id) },
                            set: { _ in state.togglePin(app.id) }
                        )) {
                            HStack(spacing: 10) {
                                AppIconView(app: app, size: 28)
                                Text(app.name)
                            }
                        }
                    }
                }
            }
        } header: {
            Text("Dock")
        } footer: {
            Text("Todos os itens também ficam no Launchpad.")
        }
    }

    private var addSiteSection: some View {
        Section {
            TextField("Nome (ex.: Notion)", text: $newName)
            TextField("Endereço (ex.: notion.so)", text: $newAddress)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Toggle("Abrir em janela vertical (versão celular)", isOn: $newVertical)
            Button("Adicionar ao Dock") {
                state.addCustomApp(name: newName, address: newAddress, vertical: newVertical)
                newName = ""
                newAddress = ""
                newVertical = false
            }
            .disabled(newAddress.trimmingCharacters(in: .whitespaces).isEmpty)
        } header: {
            Text("Adicionar site ou app web")
        } footer: {
            Text("Abre numa janela do WF Desk. O ícone oficial do site é baixado automaticamente.")
        }
    }

    private var addIPhoneAppSection: some View {
        Section {
            TextField("Nome (ex.: Nubank)", text: $nativeName)
            TextField("Endereço do app (ex.: nubank://)", text: $nativeScheme)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Site para o ícone (opcional, ex.: nubank.com.br)", text: $nativeIconSite)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Adicionar ao Dock") {
                state.addIPhoneApp(name: nativeName, scheme: nativeScheme, iconSite: nativeIconSite)
                nativeName = ""
                nativeScheme = ""
                nativeIconSite = ""
            }
            .disabled(nativeName.trimmingCharacters(in: .whitespaces).isEmpty
                      || nativeScheme.trimmingCharacters(in: .whitespaces).isEmpty)
        } header: {
            Text("Adicionar app do iPhone")
        } footer: {
            Text("O iOS não permite mostrar outro app dentro do WF Desk: o app abre no iPhone e o monitor passa a espelhá-lo. Ao voltar para o WF Desk, tudo continua onde estava.")
        }
    }

    private var addShortcutSection: some View {
        Section {
            TextField("Nome exato do atalho no app Atalhos", text: $shortcutName)
                .autocorrectionDisabled()
            TextField("Nome no Dock (opcional)", text: $shortcutLabel)
            Button("Adicionar ao Dock") {
                state.addShortcut(named: shortcutName, label: shortcutLabel)
                shortcutName = ""
                shortcutLabel = ""
            }
            .disabled(shortcutName.trimmingCharacters(in: .whitespaces).isEmpty)
        } header: {
            Text("Adicionar atalho (app Atalhos)")
        } footer: {
            Text("O atalho roda no iPhone e, ao terminar, volta automaticamente para o WF Desk.")
        }
    }

    private var customItemsSection: some View {
        Section {
            ForEach(state.customApps) { custom in
                HStack {
                    Image(systemName: custom.kind == "native" ? "iphone" : (custom.kind == "shortcut" ? "square.stack.3d.up.fill" : "globe"))
                        .foregroundColor(.secondary)
                        .frame(width: 22)
                    Text(custom.name)
                    Spacer()
                    Text(custom.kind == "web" ? (URL(string: custom.url)?.host ?? "") : custom.url)
                        .foregroundColor(.secondary)
                        .font(.footnote)
                        .lineLimit(1)
                }
            }
            .onDelete { offsets in
                let ids = offsets.map { state.customApps[$0].id }
                ids.forEach { state.removeCustomApp($0) }
            }
        } header: {
            Text("Itens adicionados")
        } footer: {
            Text("Deslize para a esquerda para remover.")
        }
    }

    private var cursorSection: some View {
        Section("Cursor") {
            VStack(alignment: .leading) {
                Text("Velocidade: \(String(format: "%.1f", state.cursorSpeed))×")
                Slider(value: $state.cursorSpeed, in: 0.5...2.5, step: 0.1)
            }
        }
    }

    private var securitySection: some View {
        Section {
            Toggle("Bloquear com Face ID / código", isOn: $state.lockEnabled)
            Button("Bloquear agora") {
                dismiss()
                state.lockNow()
            }
            .disabled(!state.lockEnabled)
        } header: {
            Text("Segurança")
        } footer: {
            Text("Ao abrir o app (ou voltar depois de um tempo), o monitor mostra a tela de bloqueio até você desbloquear no iPhone com Face ID ou o código do aparelho.")
        }
    }

    private var backupSection: some View {
        Section {
            if let url = backupURL {
                ShareLink(item: url) {
                    Label("Salvar / enviar backup", systemImage: "square.and.arrow.up")
                }
            } else {
                Button {
                    backupURL = state.exportBackup()
                } label: {
                    Label("Criar backup agora", systemImage: "externaldrive.badge.plus")
                }
            }
            Button {
                importing = true
            } label: {
                Label("Restaurar de um backup…", systemImage: "arrow.counterclockwise")
            }
        } header: {
            Text("Cópia de segurança")
        } footer: {
            Text("O backup guarda janelas, Dock, widgets, sites, atalhos, ajustes e a foto do papel de parede num arquivo .json que você pode salvar no Arquivos, iCloud ou enviar.")
        }
    }
}
