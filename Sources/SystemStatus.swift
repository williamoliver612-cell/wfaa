import Foundation
import Network
import CoreBluetooth
import AVFoundation
import MediaPlayer
import UIKit

/// Conexão de internet atual (Wi‑Fi, dados móveis, cabo).
final class NetworkStatus: ObservableObject {
    static let shared = NetworkStatus()

    enum Kind { case wifi, cellular, wired, none }

    @Published var kind: Kind = .none
    @Published var lowData = false
    private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let k: Kind
            if path.status != .satisfied { k = .none }
            else if path.usesInterfaceType(.wifi) { k = .wifi }
            else if path.usesInterfaceType(.cellular) { k = .cellular }
            else if path.usesInterfaceType(.wiredEthernet) { k = .wired }
            else { k = .wifi }
            let constrained = path.isConstrained
            DispatchQueue.main.async {
                self?.kind = k
                self?.lowData = constrained
            }
        }
        monitor.start(queue: DispatchQueue(label: "wfdesk.network"))
    }

    var symbol: String {
        switch kind {
        case .wifi: return "wifi"
        case .cellular: return "antenna.radiowaves.left.and.right"
        case .wired: return "cable.connector"
        case .none: return "wifi.slash"
        }
    }

    var label: String {
        switch kind {
        case .wifi: return "Conectado"
        case .cellular: return "Dados móveis"
        case .wired: return "Cabo / adaptador"
        case .none: return "Sem conexão"
        }
    }
}

/// Bluetooth ligado ou desligado (só leitura; o iOS não deixa apps ligarem/desligarem).
final class BluetoothStatus: NSObject, ObservableObject, CBCentralManagerDelegate {
    static let shared = BluetoothStatus()

    @Published var state: CBManagerState = .unknown
    private var manager: CBCentralManager?

    /// Só cria o gerenciador quando a Central de Controle é aberta (pede permissão na primeira vez).
    func start() {
        guard manager == nil else { return }
        manager = CBCentralManager(delegate: self, queue: nil,
                                   options: [CBCentralManagerOptionShowPowerAlertKey: false])
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        state = central.state
    }

    var isOn: Bool { state == .poweredOn }

    var label: String {
        switch state {
        case .poweredOn: return "Ligado"
        case .poweredOff: return "Desligado"
        case .unauthorized: return "Sem permissão"
        case .unsupported: return "Indisponível"
        default: return "—"
        }
    }
}

/// Volume do sistema (usa o controle de volume do próprio iOS).
final class SystemVolume: ObservableObject {
    static let shared = SystemVolume()

    @Published var level: Float = 0.5
    private weak var volumeView: MPVolumeView?
    private var observer: NSKeyValueObservation?

    /// Chamado pela tela do iPhone, que mantém um controle de volume invisível.
    func attach(_ view: MPVolumeView) {
        volumeView = view
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers])
        try? session.setActive(true)
        level = session.outputVolume
        observer = session.observe(\.outputVolume, options: [.new]) { [weak self] s, _ in
            let v = s.outputVolume
            DispatchQueue.main.async { self?.level = v }
        }
    }

    func set(_ value: Float) {
        let v = min(1, max(0, value))
        level = v
        guard let slider = volumeView?.subviews.compactMap({ $0 as? UISlider }).first else { return }
        DispatchQueue.main.async {
            slider.value = v
            slider.sendActions(for: .valueChanged)
        }
    }
}

/// Brilho da tela do iPhone.
enum PhoneBrightness {
    static var level: CGFloat { UIScreen.main.brightness }
    static func set(_ value: CGFloat) {
        UIScreen.main.brightness = min(1, max(0, value))
    }
}

/// Item da Central de Notificações do WF Desk.
struct DeskNotification: Identifiable {
    let id = UUID()
    let text: String
    let date: Date
}
