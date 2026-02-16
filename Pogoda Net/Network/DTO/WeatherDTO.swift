//
//  WeatherDTO.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/10/26.
//

import Foundation

struct WeatherDTO: Decodable {
    let name: String
    let main: Main
    let weather: [WeatherDescription]

    struct Main: Decodable {
        let temp: Double
    }

    struct WeatherDescription: Decodable {
        let description: String
    }
}
