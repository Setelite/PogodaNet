//
//  OnboardingCoordinator.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/8/26.
//

import UIKit

final class OnboardingCoordinator: Coordinator {

    let navigationController: UINavigationController

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func start() {
        let viewController = OnboardingViewController()
        viewController.onFinish = { [weak self] in
            self?.showMain()
        }

        navigationController.setViewControllers([viewController], animated: false)
    }

    private func showMain() {
        let coordinator = MainCoordinator(navigationController: navigationController)
        coordinator.start()
    }
}
