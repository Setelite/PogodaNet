//
//  CityStorage.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/12/26.
//

import Foundation

protocol CityStorageProtocol {
    func loadCities() -> [String]
    func saveCities(_ cities: [String])
}

final class CityStorage: CityStorageProtocol {

    private let key = "saved_cities"

    func loadCities() -> [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    func saveCities(_ cities: [String]) {
        UserDefaults.standard.set(cities, forKey: key)
    }
}
