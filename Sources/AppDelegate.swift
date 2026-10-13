import UIKit
import SwiftUI

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        _ = DesktopState.shared
        GamepadManager.shared.start()
        return true
    }

    // Decide qual "tela" o iOS está pedindo: a do iPhone ou a do monitor externo.
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let role = connectingSceneSession.role
        if role == .windowExternalDisplayNonInteractive {
            let config = UISceneConfiguration(name: "Monitor", sessionRole: role)
            config.delegateClass = ExternalSceneDelegate.self
            return config
        }
        let config = UISceneConfiguration(name: "iPhone", sessionRole: role)
        config.delegateClass = PhoneSceneDelegate.self
        return config
    }
}

/// Tela do iPhone: vira touchpad + teclado.
final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = TouchpadViewController()
        window.makeKeyAndVisible()
        self.window = window
    }

    // Salva a sessão sempre que o app sai da tela.
    func sceneWillResignActive(_ scene: UIScene) {
        DesktopState.shared.saveSession()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        DesktopState.shared.appDidEnterBackground()
    }

    // Bloqueia de novo (se ativado) quando o app volta depois de um tempo fora.
    func sceneWillEnterForeground(_ scene: UIScene) {
        DesktopState.shared.appWillEnterForeground()
    }

    // Retorno de um atalho (wfdesk://) — nada a fazer além de voltar ao app.
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {}
}

/// Tela do monitor: área de trabalho em resolução cheia (ex.: 1920×1080).
final class ExternalSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        let host = UIHostingController(rootView: DesktopView().environmentObject(DesktopState.shared))
        host.view.backgroundColor = .black
        window.rootViewController = host
        window.isHidden = false
        self.window = window

        DesktopState.shared.externalConnected = true
        UIApplication.shared.isIdleTimerDisabled = true
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        DesktopState.shared.externalConnected = false
        UIApplication.shared.isIdleTimerDisabled = false
        window = nil
    }
}
