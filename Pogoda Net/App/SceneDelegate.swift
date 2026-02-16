//
//  SceneDelegate.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/9/26.
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        let onboarding = OnboardingViewController()
        onboarding.onFinish = { [weak self] in
            self?.setMainAsRoot()
        }

        window.rootViewController = onboarding
        window.makeKeyAndVisible()
        self.window = window
    }

    private func setMainAsRoot() {
        let main = MainViewController()
        let navigation = UINavigationController(rootViewController: main)
        window?.rootViewController = navigation
    }
}
