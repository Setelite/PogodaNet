//
//  Coordinator.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/8/26.
//

import UIKit

protocol Coordinator: AnyObject {
    var navigationController: UINavigationController { get }
    func start()
}
