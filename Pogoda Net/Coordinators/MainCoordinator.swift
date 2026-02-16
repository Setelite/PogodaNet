//
//  MainCoordinator.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/8/26.
//

import UIKit

final class MainCoordinator: Coordinator {

    let navigationController: UINavigationController

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func start() {
        let viewController = UIViewController()
        viewController.view.backgroundColor = .systemBackground
        viewController.title = "Weather"

        navigationController.setViewControllers([viewController], animated: true)
    }
}
