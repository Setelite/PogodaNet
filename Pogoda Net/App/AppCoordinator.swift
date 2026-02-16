//
//  AppCoordinator.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/8/26.
//

import UIKit

final class AppCoordinator: Coordinator {

    let navigationController: UINavigationController
    private let window: UIWindow

    init(window: UIWindow) {
        self.window = window
        self.navigationController = UINavigationController()
    }

    func start() {
        showOnboarding()

        window.rootViewController = navigationController
        window.makeKeyAndVisible()
    }

    private func showOnboarding() {
        let coordinator = OnboardingCoordinator(navigationController: navigationController)
        coordinator.start()
    }

    private func showMain() {
        let coordinator = MainCoordinator(navigationController: navigationController)
        coordinator.start()
    }
}
