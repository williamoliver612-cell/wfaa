import UIKit
import SwiftUI
import Combine
import UniformTypeIdentifiers
import MediaPlayer

/// Tela do iPhone: touchpad, botões rápidos, teclado e modo desenho.
final class TouchpadViewController: UIViewController, UIDocumentPickerDelegate {
    private let state = DesktopState.shared
    private let statusLabel = UILabel()
    private let pad = TouchpadView()
    private let keyInput = KeyInputView()
    private let lockOverlay = UIView()
    private let drawBar = UIStackView()
    private var importDestination = "Documentos"
    private var bag = Set<AnyCancellable>()

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var canBecomeFirstResponder: Bool { true }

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
            makeButton("Desenhar", "pencil.tip") { [weak self] in self?.state.toggleDrawMode() },
            makeButton("Ajustes", "gearshape.fill") { [weak self] in self?.showSettings() },
        ])
        buttons.axis = .horizontal
        buttons.distribution = .fillEqually
        buttons.spacing = 8

        setupDrawBar()

        for v in [header, pad, drawBar, buttons, keyInput] as [UIView] {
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
            pad.bottomAnchor.constraint(equalTo: drawBar.topAnchor, constant: -10),

            drawBar.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 16),
            drawBar.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -16),
            drawBar.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -10),

            buttons.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            buttons.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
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
        pad.onStrokeBegan = { [weak self] in self?.state.strokeBegan() }
        pad.onStrokeEnded = { [weak self] in self?.state.strokeEnded() }

        keyInput.onText = { [weak self] text in self?.state.typeText(text) }
        keyInput.onDelete = { [weak self] in self?.state.deleteBackward() }

        // Controle de volume invisível, usado pelo controle "Som" da Central de Controle.
        let volumeView = MPVolumeView(frame: CGRect(x: -200, y: -200, width: 100, height: 40))
        volumeView.alpha = 0.01
        volumeView.isUserInteractionEnabled = false
        view.addSubview(volumeView)
        SystemVolume.shared.attach(volumeView)

        setupLockOverlay()
        bindState()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !keyInput.isFirstResponder { becomeFirstResponder() }
    }

    private func bindState() {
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

        state.requestImport
            .receive(on: DispatchQueue.main)
            .sink { [weak self] dest in self?.presentImporter(destination: dest) }
            .store(in: &bag)

        state.requestShare
            .receive(on: DispatchQueue.main)
            .sink { [weak self] urls in self?.presentShare(urls) }
            .store(in: &bag)

        // Abre o teclado sozinho quando um campo de texto é clicado no monitor.
        state.$keyboardTarget
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] target in
                guard let self = self else { return }
                if target == .idle {
                    if self.keyInput.isFirstResponder {
                        self.keyInput.resignFirstResponder()
                        self.becomeFirstResponder()
                    }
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

        state.draw.$active
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] active in
                guard let self = self else { return }
                self.pad.drawMode = active
                UIView.animate(withDuration: 0.2) { self.drawBar.isHidden = !active }
            }
            .store(in: &bag)
    }

    // MARK: Modo desenho

    private func setupDrawBar() {
        drawBar.axis = .horizontal
        drawBar.spacing = 8
        drawBar.distribution = .fill
        drawBar.alignment = .center
        drawBar.isHidden = true

        for hex in DrawModel.colors {
            let b = UIButton(type: .system)
            b.backgroundColor = UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                                        blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
            b.layer.cornerRadius = 15
            b.layer.borderWidth = 2
            b.layer.borderColor = UIColor(white: 1, alpha: 0.4).cgColor
            b.widthAnchor.constraint(equalToConstant: 30).isActive = true
            b.heightAnchor.constraint(equalToConstant: 30).isActive = true
            b.addAction(UIAction { [weak self] _ in self?.state.draw.color = hex }, for: .touchUpInside)
            drawBar.addArrangedSubview(b)
        }
        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        drawBar.addArrangedSubview(spacer)
        drawBar.addArrangedSubview(smallButton("arrow.uturn.backward") { [weak self] in self?.state.draw.undo() })
        drawBar.addArrangedSubview(smallButton("trash") { [weak self] in self?.state.draw.clear() })
        drawBar.addArrangedSubview(smallButton("square.and.arrow.down") { [weak self] in self?.state.saveDrawing() })
        drawBar.heightAnchor.constraint(equalToConstant: 36).isActive = true
    }

    private func smallButton(_ symbol: String, action: @escaping () -> Void) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.image = UIImage(systemName: symbol)
        config.baseBackgroundColor = UIColor(white: 0.18, alpha: 1)
        config.baseForegroundColor = .white
        config.cornerStyle = .capsule
        return UIButton(configuration: config, primaryAction: UIAction { _ in action() })
    }

    // MARK: Bloqueio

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

    // MARK: Ajustes, importar, compartilhar

    private func showSettings() {
        guard presentedViewController == nil, !state.locked else { return }
        keyInput.resignFirstResponder()
        let host = UIHostingController(rootView: PhoneSettingsView().environmentObject(state))
        host.modalPresentationStyle = .pageSheet
        host.sheetPresentationController?.detents = [.large()]
        host.overrideUserInterfaceStyle = .dark
        present(host, animated: true)
    }

    private func presentImporter(destination: String) {
        guard presentedViewController == nil, !state.locked else { return }
        importDestination = destination
        keyInput.resignFirstResponder()
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.allowsMultipleSelection = true
        picker.delegate = self
        present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        let count = FileService.importFiles(urls, to: importDestination)
        state.showToast(count == 1 ? "1 arquivo importado" : "\(count) arquivos importados")
        state.refreshFileManagers()
    }

    private func presentShare(_ urls: [URL]) {
        guard !urls.isEmpty, presentedViewController == nil else { return }
        keyInput.resignFirstResponder()
        let sheet = UIActivityViewController(activityItems: urls, applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = view
        present(sheet, animated: true)
        state.showToast("Escolha no iPhone onde compartilhar")
    }

    private func toggleKeyboard() {
        if keyInput.isFirstResponder {
            keyInput.resignFirstResponder()
            becomeFirstResponder()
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
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 11, weight: .medium)
            return a
        }
        return UIButton(configuration: config, primaryAction: UIAction { _ in action() })
    }

    // MARK: Teclado físico (atalhos e teclas para jogos)

    override var keyCommands: [UIKeyCommand]? {
        let list: [(String, UIKeyModifierFlags, Selector, String)] = [
            ("t", .command, #selector(cmdNewTab), "Nova aba"),
            ("w", .command, #selector(cmdCloseTab), "Fechar aba"),
            ("n", .command, #selector(cmdNewWindow), "Nova janela"),
            ("l", .command, #selector(cmdAddress), "Barra de endereço"),
            ("r", .command, #selector(cmdReload), "Recarregar"),
            (" ", .command, #selector(cmdLaunchpad), "Launchpad"),
            ("f", .command, #selector(cmdFullScreen), "Tela cheia"),
            ("c", .command, #selector(cmdCopy), "Copiar"),
            ("v", .command, #selector(cmdPaste), "Colar"),
            ("=", .command, #selector(cmdZoomIn), "Aumentar zoom"),
            ("-", .command, #selector(cmdZoomOut), "Diminuir zoom"),
            ("]", .command, #selector(cmdNextTab), "Próxima aba"),
            ("[", .command, #selector(cmdPrevTab), "Aba anterior"),
            (UIKeyCommand.inputRightArrow, .control, #selector(cmdNextSpace), "Próxima mesa"),
            (UIKeyCommand.inputLeftArrow, .control, #selector(cmdPrevSpace), "Mesa anterior"),
        ]
        return list.map { input, flags, action, title in
            let command = UIKeyCommand(title: title, action: action, input: input, modifierFlags: flags)
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    @objc private func cmdNewTab() { state.newTab() }
    @objc private func cmdCloseTab() { state.closeTabOrWindow() }
    @objc private func cmdNewWindow() { if let b = state.app("navegador") { state.open(b) } }
    @objc private func cmdAddress() { state.focusAddressBar() }
    @objc private func cmdReload() { state.frontWindow?.reloadPage() }
    @objc private func cmdLaunchpad() { state.toggleLaunchpad() }
    @objc private func cmdFullScreen() { if let w = state.frontWindow { state.toggleFullScreen(w) } }
    @objc private func cmdCopy() { state.copyFromFront() }
    @objc private func cmdPaste() { state.pasteFromClipboard() }
    @objc private func cmdZoomIn() { state.frontWindow?.zoom(by: 0.1) }
    @objc private func cmdZoomOut() { state.frontWindow?.zoom(by: -0.1) }
    @objc private func cmdNextTab() { state.cycleTab(1) }
    @objc private func cmdPrevTab() { state.cycleTab(-1) }
    @objc private func cmdNextSpace() { state.switchSpace(to: state.currentSpace + 1) }
    @objc private func cmdPrevSpace() { state.switchSpace(to: state.currentSpace - 1) }

    /// Teclas soltas (setas, espaço, WASD...) vão para a página da frente — útil para jogos.
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for press in presses {
            guard let key = press.key else { continue }
            if key.keyCode == .keyboardEscape, state.escapePressed() { handled = true; continue }
            if key.modifierFlags.contains(.command) || key.modifierFlags.contains(.control) { continue }
            let info = KeyMap.info(for: key)
            if state.forwardKey(down: true, key: info.key, code: info.code, keyCode: info.keyCode,
                                shift: key.modifierFlags.contains(.shift)) {
                handled = true
            }
        }
        if !handled { super.pressesBegan(presses, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for press in presses {
            guard let key = press.key else { continue }
            if key.modifierFlags.contains(.command) || key.modifierFlags.contains(.control) { continue }
            let info = KeyMap.info(for: key)
            if state.forwardKey(down: false, key: info.key, code: info.code, keyCode: info.keyCode,
                                shift: key.modifierFlags.contains(.shift)) {
                handled = true
            }
        }
        if !handled { super.pressesEnded(presses, with: event) }
    }
}

/// Converte uma tecla física para os nomes usados pelas páginas web.
enum KeyMap {
    static func info(for key: UIKey) -> (key: String, code: String, keyCode: Int) {
        switch key.keyCode {
        case .keyboardUpArrow: return ("ArrowUp", "ArrowUp", 38)
        case .keyboardDownArrow: return ("ArrowDown", "ArrowDown", 40)
        case .keyboardLeftArrow: return ("ArrowLeft", "ArrowLeft", 37)
        case .keyboardRightArrow: return ("ArrowRight", "ArrowRight", 39)
        case .keyboardSpacebar: return (" ", "Space", 32)
        case .keyboardReturnOrEnter: return ("Enter", "Enter", 13)
        case .keyboardEscape: return ("Escape", "Escape", 27)
        case .keyboardTab: return ("Tab", "Tab", 9)
        case .keyboardDeleteOrBackspace: return ("Backspace", "Backspace", 8)
        case .keyboardLeftShift: return ("Shift", "ShiftLeft", 16)
        case .keyboardRightShift: return ("Shift", "ShiftRight", 16)
        default:
            let chars = key.charactersIgnoringModifiers
            let upper = chars.uppercased()
            if let scalar = upper.unicodeScalars.first, upper.count == 1 {
                let v = Int(scalar.value)
                if v >= 65 && v <= 90 { return (key.characters, "Key" + upper, v) }
                if v >= 48 && v <= 57 { return (key.characters, "Digit" + upper, v) }
                return (key.characters, upper, v)
            }
            return (chars, chars, 0)
        }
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
    var onStrokeBegan: (() -> Void)?
    var onStrokeEnded: (() -> Void)?

    /// No modo desenho, deslizar um dedo desenha.
    var drawMode = false {
        didSet { hint.text = drawMode ? "Deslize para desenhar na tela\nDois dedos = mover o cursor sem desenhar" : Self.defaultHint }
    }

    private static let defaultHint = """
    Deslize para mover o cursor
    Toque para clicar • Dois dedos tocando = clique direito
    Dois dedos deslizando = rolar
    Toque e arraste, segure e arraste
    ou três dedos = arrastar janelas e widgets
    """

    private let hint = UILabel()
    private var lastPan = CGPoint.zero
    private var lastScroll = CGPoint.zero
    private var lastPress = CGPoint.zero
    private var lastThree = CGPoint.zero
    private var lastTapDate = Date.distantPast
    private var dragging = false        // arrasto ativo (qualquer gesto)
    private var tapDragging = false     // toque + arraste
    private var stroking = false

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

        hint.text = Self.defaultHint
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
        guard !dragging, !drawMode else { return }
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
            if drawMode {
                stroking = true
                onStrokeBegan?()
            } else if Date().timeIntervalSince(lastTapDate) < 0.35 && !dragging {
                // Toque e, logo em seguida, arraste = arrastar (como no trackpad do Mac).
                tapDragging = true
                beginDrag()
            }
        case .changed:
            if dragging && !tapDragging { return } // arrasto controlado por outro gesto
            let v = g.velocity(in: self)
            let gain: CGFloat = (tapDragging || drawMode) ? 2.2 : 1.6 + min(hypot(v.x, v.y) / 600, 3.0)
            onMove?(CGSize(width: (t.x - lastPan.x) * gain, height: (t.y - lastPan.y) * gain))
            lastPan = t
        default:
            lastPan = .zero
            if stroking {
                stroking = false
                onStrokeEnded?()
            }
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
            if drawMode {
                // No modo desenho, dois dedos movem o cursor sem desenhar.
                onMove?(CGSize(width: (t.x - lastScroll.x) * 2.2, height: (t.y - lastScroll.y) * 2.2))
            } else {
                onScroll?(CGSize(width: -(t.x - lastScroll.x) * 2.5, height: -(t.y - lastScroll.y) * 2.5))
            }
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
        guard !drawMode else { return }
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
