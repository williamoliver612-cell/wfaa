import GameController
import QuartzCore
import UIKit

/// Controle de jogo (Xbox, PlayStation, MFi) usado como mouse na área de trabalho.
/// Em tela cheia, os botões ficam livres para os jogos do navegador.
final class GamepadManager: NSObject {
    static let shared = GamepadManager()

    private var link: CADisplayLink?
    private var lastTime: CFTimeInterval = 0
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        NotificationCenter.default.addObserver(self, selector: #selector(connected(_:)),
                                               name: .GCControllerDidConnect, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(disconnected(_:)),
                                               name: .GCControllerDidDisconnect, object: nil)
        GCController.startWirelessControllerDiscovery(completionHandler: nil)
        GCController.controllers().forEach { setup($0) }
    }

    @objc private func connected(_ note: Notification) {
        guard let controller = note.object as? GCController else { return }
        setup(controller)
        DesktopState.shared.showToast("Controle conectado: \(controller.vendorName ?? "controle")")
    }

    @objc private func disconnected(_ note: Notification) {
        if GCController.controllers().isEmpty {
            link?.invalidate()
            link = nil
        }
        DesktopState.shared.showToast("Controle desconectado")
    }

    /// Jogo em tela cheia: o controle vai para a página, não para o cursor.
    private var gameMode: Bool {
        DesktopState.shared.frontWindow?.isFullScreen == true
    }

    private func setup(_ controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }
        let state = DesktopState.shared

        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed, self?.gameMode == false else { return }
            state.click()
        }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed, self?.gameMode == false else { return }
            if !state.escapePressed() { state.goBackInFrontWindow() }
        }
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed, self?.gameMode == false else { return }
            state.rightClick()
        }
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed, self?.gameMode == false else { return }
            state.toggleLaunchpad()
        }
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed, self?.gameMode == false else { return }
            state.switchSpace(to: state.currentSpace - 1)
        }
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed, self?.gameMode == false else { return }
            state.switchSpace(to: state.currentSpace + 1)
        }
        pad.buttonMenu.pressedChangedHandler = { _, _, pressed in
            guard pressed, let w = state.frontWindow else { return }
            state.toggleFullScreen(w)
        }

        if link == nil {
            let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
            l.add(to: .main, forMode: .common)
            link = l
            lastTime = 0
        }
    }

    @objc private func tick(_ l: CADisplayLink) {
        let dt = lastTime == 0 ? 1.0 / 60.0 : min(0.05, l.timestamp - lastTime)
        lastTime = l.timestamp
        guard !gameMode, let pad = GCController.controllers().compactMap({ $0.extendedGamepad }).first else { return }
        let state = DesktopState.shared

        let lx = CGFloat(pad.leftThumbstick.xAxis.value)
        let ly = CGFloat(pad.leftThumbstick.yAxis.value)
        let magnitude = hypot(lx, ly)
        if magnitude > 0.15 {
            let speed: CGFloat = 900 * magnitude * magnitude
            state.moveCursor(by: CGSize(width: lx / magnitude * speed * CGFloat(dt) / CGFloat(state.cursorSpeed),
                                        height: -ly / magnitude * speed * CGFloat(dt) / CGFloat(state.cursorSpeed)))
        }

        let ry = CGFloat(pad.rightThumbstick.yAxis.value)
        let rx = CGFloat(pad.rightThumbstick.xAxis.value)
        if abs(ry) > 0.2 || abs(rx) > 0.2 {
            state.scroll(by: CGSize(width: rx * 1400 * CGFloat(dt), height: -ry * 1400 * CGFloat(dt)))
        }
    }
}
