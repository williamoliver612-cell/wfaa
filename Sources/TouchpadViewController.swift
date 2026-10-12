import UIKit
import SwiftUI
import Combine

/// Tela do iPhone: touchpad, botões rápidos e teclado.
final class TouchpadViewController: UIViewController {
    private let state = DesktopState.shared
    private let statusLabel = UILabel()
    private let pad = TouchpadView()
    private let keyInput = KeyInputView()
    private let lockOverlay = UIView()
    private var bag = Set<AnyCancellable>()

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1)

        let titleLabel = UILabel()
        titleLabel.text = "WF Desk"
        titleLabel.font = .systemFont(ofSize: 22, weight: .bold)
        titleLabel.textColor = .white

        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.numberOfLines = 0

        let header = UIStackView(arrangedSubviews: [titleLabel, statusLabel])
        header.axis = .vertical
        header.spacing = 4

        let buttons = UIStackView(arrangedSubviews: [
            makeButton("Launchpad", "square.grid.3x3.fill") { [weak self] in self?.state.toggleLaunchpad() },
            makeButton("Voltar", "chevron.left") { [weak self] in self?.state.goBackInFrontWindow() },
            makeButton("Teclado", "keyboard") { [weak self] in self?.toggleKeyboard() },
            makeButton("Ajustes", "gearshape.fill") { [weak self] in self?.showSettings() },
        ])
        buttons.axis = .horizontal
        buttons.distribution = .fillEqually
        buttons.spacing = 10

        for v in [header, pad, buttons, keyInput] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
        }

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: g.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            header.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),

            pad.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 16),
            pad.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 16),
            pad.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -16),
            pad.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -12),

            buttons.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 16),
            buttons.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -16),
            buttons.heightAnchor.constraint(equalToConstant: 64),
            buttons.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -12),

            keyInput.widthAnchor.constraint(equalToConstant: 1),
            keyInput.heightAnchor.constraint(equalToConstant: 1),
            keyInput.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyInput.topAnchor.constraint(equalTo: view.topAnchor),
        ])

        let haptic = UIImpactFeedbackGenerator(style: .light)
        pad.onMove = { [weak self] d in self?.state.moveCursor(by: d) }
        pad.onClick = { [weak self] in
            haptic.impactOccurred()
            self?.state.click()
        }
        pad.onRightClick = { [weak self] in
            haptic.impactOccurred(intensity: 0.8)
            self?.state.rightClick()
        }
        pad.onScroll = { [weak self] d in self?.state.scroll(by: d) }
        pad.onDragBegan = { [weak self] in
            haptic.impactOccurred(intensity: 1)
            self?.state.pressBegan()
        }
        pad.onDragEnded = { [weak self] in self?.state.pressEnded() }

        keyInput.onText = { [weak self] text in self?.state.typeText(text) }
        keyInput.onDelete = { [weak self] in self?.state.deleteBackward() }

        setupLockOverlay()

        state.$externalConnected
            .combineLatest(state.$screenSize)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] connected, size in self?.updateStatus(connected: connected, size: size) }
            .store(in: &bag)

        // "Ajustes do Sistema…" clicado no monitor abre os ajustes aqui no iPhone.
        state.openPhoneSettings
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.showSettings() }
            .store(in: &bag)

        // Abre o teclado sozinho quando um campo de texto é clicado no monitor.
        state.$keyboardTarget
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] target in
                guard let self = self else { return }
                if target == .idle {
                    if self.keyInput.isFirstResponder { self.keyInput.resignFirstResponder() }
                } else if !self.keyInput.isFirstResponder && self.presentedViewController == nil {
                    self.keyInput.becomeFirstResponder()
                }
            }
            .store(in: &bag)

        state.$locked
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] locked in
                guard let self = self else { return }
                self.lockOverlay.isHidden = !locked
                if locked {
                    self.keyInput.resignFirstResponder()
                    self.view.bringSubviewToFront(self.lockOverlay)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.state.unlock() }
                }
            }
            .store(in: &bag)
    }

    private func setupLockOverlay() {
        lockOverlay.backgroundColor = UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 0.97)
        lockOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(lockOverlay)

        let icon = UIImageView(image: UIImage(systemName: "lock.fill"))
        icon.tintColor = .white
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 44, weight: .medium)

        let label = UILabel()
        label.text = "WF Desk bloqueado"
        label.font = .systemFont(ofSize: 22, weight: .bold)
        label.textColor = .white

        var config = UIButton.Configuration.filled()
        config.title = "Desbloquear"
        config.image = UIImage(systemName: "faceid")
        config.imagePadding = 8
        config.cornerStyle = .capsule
        let button = UIButton(configuration: config, primaryAction: UIAction { [weak self] _ in self?.state.unlock() })

        let stack = UIStackView(arrangedSubviews: [icon, label, button])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        lockOverlay.addSubview(stack)

        NSLayoutConstraint.activate([
            lockOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            lockOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            lockOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            lockOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.centerXAnchor.constraint(equalTo: lockOverlay.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: lockOverlay.centerYAnchor),
        ])
        lockOverlay.isHidden = true
    }

    private func updateStatus(connected: Bool, size: CGSize) {
        if connected {
            statusLabel.text = "Monitor conectado • \(Int(size.width))×\(Int(size.height))"
            statusLabel.textColor = .systemGreen
        } else {
            statusLabel.text = "Conecte o iPhone a um monitor (adaptador USB-C → HDMI) para abrir a área de trabalho."
            statusLabel.textColor = UIColor(white: 0.7, alpha: 1)
        }
    }

    private func showSettings() {
        guard presentedViewController == nil, !state.locked else { return }
        keyInput.resignFirstResponder()
        let host = UIHostingController(rootView: PhoneSettingsView().environmentObject(state))
        host.modalPresentationStyle = .pageSheet
        host.sheetPresentationController?.detents = [.large()]
        host.overrideUserInterfaceStyle = .dark
        present(host, animated: true)
    }

    private func toggleKeyboard() {
        if keyInput.isFirstResponder {
            keyInput.resignFirstResponder()
        } else {
            keyInput.becomeFirstResponder()
        }
    }

    private func makeButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.title = title
        config.image = UIImage(systemName: symbol)
        config.imagePlacement = .top
        config.imagePadding = 6
        config.baseBackgroundColor = UIColor(white: 0.16, alpha: 1)
        config.baseForegroundColor = .white
        config.cornerStyle = .large
        return UIButton(configuration: config, primaryAction: UIAction { _ in action() })
    }
}

/// Área sensível ao toque que funciona como o trackpad de um Mac.
final class TouchpadView: UIView, UIGestureRecognizerDelegate {
    var onMove: ((CGSize) -> Void)?
    var onClick: (() -> Void)?
    var onRightClick: (() -> Void)?
    var onScroll: ((CGSize) -> Void)?
    var onDragBegan: (() -> Void)?
    var onDragEnded: (() -> Void)?

    private var lastPan = CGPoint.zero
    private var lastScroll = CGPoint.zero
    private var lastPress = CGPoint.zero
    private var lastThree = CGPoint.zero
    private var lastTapDate = Date.distantPast
    private var dragging = false        // arrasto ativo (qualquer gesto)
    private var tapDragging = false     // toque + arraste

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) não suportado")
    }

    private func setup() {
        backgroundColor = UIColor(white: 0.11, alpha: 1)
        layer.cornerRadius = 28
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = UIColor(white: 1, alpha: 0.08).cgColor
        isMultipleTouchEnabled = true

        let hint = UILabel()
        hint.text = """
        Deslize para mover o cursor
        Toque para clicar • Dois dedos tocando = clique direito
        Dois dedos deslizando = rolar
        Toque e arraste, segure e arraste
        ou três dedos = arrastar janelas e widgets
        """
        hint.numberOfLines = 0
        hint.textAlignment = .center
        hint.font = .systemFont(ofSize: 13)
        hint.textColor = UIColor(white: 1, alpha: 0.3)
        hint.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hint)
        NSLayoutConstraint.activate([
            hint.centerXAnchor.constraint(equalTo: centerXAnchor),
            hint.centerYAnchor.constraint(equalTo: centerYAnchor),
            hint.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
        ])

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = self

        let scroll = UIPanGestureRecognizer(target: self, action: #selector(handleScroll(_:)))
        scroll.minimumNumberOfTouches = 2
        scroll.maximumNumberOfTouches = 2
        scroll.delegate = self

        let three = UIPanGestureRecognizer(target: self, action: #selector(handleThreeFinger(_:)))
        three.minimumNumberOfTouches = 3
        three.maximumNumberOfTouches = 3
        three.delegate = self

        let press = UILongPressGestureRecognizer(target: self, action: #selector(handlePress(_:)))
        press.minimumPressDuration = 0.3
        press.allowableMovement = 12
        press.delegate = self

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.require(toFail: press)

        let twoFingerTap = UITapGestureRecognizer(target: self, action: #selector(handleTwoFingerTap(_:)))
        twoFingerTap.numberOfTouchesRequired = 2

        [pan, scroll, three, press, tap, twoFingerTap].forEach { addGestureRecognizer($0) }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    private func beginDrag() {
        guard !dragging else { return }
        dragging = true
        onDragBegan?()
    }

    private func endDrag() {
        guard dragging else { return }
        dragging = false
        onDragEnded?()
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: self)
        switch g.state {
        case .began:
            lastPan = t
            // Toque e, logo em seguida, arraste = arrastar (como no trackpad do Mac).
            if Date().timeIntervalSince(lastTapDate) < 0.35 && !dragging {
                tapDragging = true
                beginDrag()
            }
        case .changed:
            if dragging && !tapDragging { return } // arrasto controlado por outro gesto
            let v = g.velocity(in: self)
            let gain: CGFloat = tapDragging ? 2.2 : 1.6 + min(hypot(v.x, v.y) / 600, 3.0)
            onMove?(CGSize(width: (t.x - lastPan.x) * gain, height: (t.y - lastPan.y) * gain))
            lastPan = t
        default:
            lastPan = .zero
            if tapDragging {
                tapDragging = false
                endDrag()
            }
        }
    }

    @objc private func handleScroll(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: self)
        switch g.state {
        case .began:
            lastScroll = t
        case .changed:
            onScroll?(CGSize(width: -(t.x - lastScroll.x) * 2.5, height: -(t.y - lastScroll.y) * 2.5))
            lastScroll = t
        default:
            lastScroll = .zero
        }
    }

    @objc private func handleThreeFinger(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: self)
        switch g.state {
        case .began:
            lastThree = t
            beginDrag()
        case .changed:
            onMove?(CGSize(width: (t.x - lastThree.x) * 2.2, height: (t.y - lastThree.y) * 2.2))
            lastThree = t
        default:
            lastThree = .zero
            endDrag()
        }
    }

    @objc private func handlePress(_ g: UILongPressGestureRecognizer) {
        let p = g.location(in: self)
        switch g.state {
        case .began:
            lastPress = p
            beginDrag()
        case .changed:
            onMove?(CGSize(width: (p.x - lastPress.x) * 2.2, height: (p.y - lastPress.y) * 2.2))
            lastPress = p
        case .ended, .cancelled, .failed:
            if !tapDragging { endDrag() }
        default:
            break
        }
    }

    @objc private func handleTap(_ g: UITapGestureRecognizer) {
        guard g.state == .ended else { return }
        lastTapDate = Date()
        onClick?()
    }

    @objc private func handleTwoFingerTap(_ g: UITapGestureRecognizer) {
        if g.state == .ended { onRightClick?() }
    }
}

/// View invisível que recebe o teclado do iPhone (ou teclado Bluetooth).
final class KeyInputView: UIView, UIKeyInput {
    var onText: ((String) -> Void)?
    var onDelete: (() -> Void)?

    var autocorrectionType: UITextAutocorrectionType = .no
    var autocapitalizationType: UITextAutocapitalizationType = .none
    var spellCheckingType: UITextSpellCheckingType = .no
    var keyboardAppearance: UIKeyboardAppearance = .dark
    var returnKeyType: UIReturnKeyType = .go

    override var canBecomeFirstResponder: Bool { true }
    var hasText: Bool { true }

    func insertText(_ text: String) { onText?(text) }
    func deleteBackward() { onDelete?() }
}
