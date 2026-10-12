import SwiftUI
import PhotosUI

/// Ajustes no iPhone: papel de parede, widgets, Dock, sites e cursor.
struct PhoneSettingsView: View {
    @EnvironmentObject var state: DesktopState
    @Environment(\.dismiss) private var dismiss

    @State private var photoItem: PhotosPickerItem?
    @State private var newName = ""
    @State private var newAddress = ""
    @State private var newVertical = false
    @State private var confirmReset = false

    var body: some View {
        NavigationView {
            Form {
                wallpaperSection
                widgetsSection
                dockSection
                addSiteSection
                if !state.customApps.isEmpty { customSitesSection }
                cursorSection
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
        }
        .preferredColorScheme(.dark)
    }

    // MARK: Seções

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
            TextField("Cidade do widget de clima", text: $state.weatherCity)
        } header: {
            Text("Widgets")
        } footer: {
            Text("No monitor, segure e arraste um widget para mudar de lugar.")
        }
    }

    private var dockSection: some View {
        Section("Dock") {
            ForEach(state.apps) { app in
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
            Text("O ícone oficial do site é baixado automaticamente.")
        }
    }

    private var customSitesSection: some View {
        Section("Sites adicionados") {
            ForEach(state.customApps) { custom in
                HStack {
                    Text(custom.name)
                    Spacer()
                    Text(URL(string: custom.url)?.host ?? "")
                        .foregroundColor(.secondary)
                        .font(.footnote)
                }
            }
            .onDelete { offsets in
                let ids = offsets.map { state.customApps[$0].id }
                ids.forEach { state.removeCustomApp($0) }
            }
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
}
