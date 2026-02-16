//
//  WeatherViewModelProtocol.swift .swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/12/26.
//

import Foundation

protocol WeatherViewModelProtocol: AnyObject {
    var onUpdate: (() -> Void)? { get set }
    var onError: ((String) -> Void)? { get set }

    func viewDidLoad()
    func setDisplayedDaysCount(_ count: Int)
    func reloadData()

    var cityName: String { get }
    var temperatureText: String { get }
    var descriptionText: String { get }
    var dailyForecast: [DailyForecast] { get }
    var hourlyForecast: [HourlyForecast] { get }
    var displayedDaysCount: Int { get }
}
