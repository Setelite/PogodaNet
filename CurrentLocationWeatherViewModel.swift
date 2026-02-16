//
//  CurrentLocationWeatherViewModel.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/11/26.
//

import Foundation
import CoreLocation

@MainActor
final class CurrentLocationWeatherViewModel: WeatherViewModelProtocol {

    // MARK: - Output

    var onUpdate: (() -> Void)?
    var onError: ((String) -> Void)?

    // MARK: - Dependencies

    private let weatherService: WeatherServiceProtocol
    private let locationService: LocationServiceProtocol

    // MARK: - State

    private(set) var weather: Weather?
    private(set) var dailyForecast: [DailyForecast] = []
    private(set) var hourlyForecast: [HourlyForecast] = []
    private(set) var displayedDaysCount: Int = UserDefaults.standard.integer(forKey: ForecastSettings.daysCountKey)
    private var allDailyForecast: [DailyForecast] = []
    private var allHourlyForecast: [HourlyForecast] = []
    private var lastCoordinate: CLLocationCoordinate2D?

    // MARK: - Init

    init(
        weatherService: WeatherServiceProtocol = WeatherService(),
        locationService: LocationServiceProtocol = LocationService.shared
    ) {
        self.weatherService = weatherService
        self.locationService = locationService
        bindLocation()
    }

    // MARK: - Lifecycle

    func viewDidLoad() {
        let savedCount = UserDefaults.standard.integer(forKey: ForecastSettings.daysCountKey)
        displayedDaysCount = savedCount == 0 ? ForecastSettings.defaultDaysCount : savedCount

        locationService.requestPermission { [weak self] granted in
            guard granted else {
                self?.onError?("Нет доступа к геолокации")
                return
            }

            self?.locationService.requestLocation()
        }
    }

    func setDisplayedDaysCount(_ count: Int) {
        displayedDaysCount = count
        dailyForecast = Array(allDailyForecast.prefix(count))
        onUpdate?()
    }

    func reloadData() {
        guard let coordinate = lastCoordinate else {
            locationService.requestLocation()
            return
        }

        Task {
            await loadWeather(
                latitude: coordinate.latitude,
                longitude: coordinate.longitude
            )
        }
    }

    // MARK: - Binding

    private func bindLocation() {

        locationService.onLocationUpdate = { [weak self] coordinate in
            guard let self else { return }
            self.lastCoordinate = coordinate

            Task {
                await self.loadWeather(
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude
                )
            }
        }

        locationService.onError = { [weak self] _ in
            self?.onError?("Не удалось определить местоположение")
        }
    }

    // MARK: - Private

    private func loadWeather(
        latitude: Double,
        longitude: Double
    ) async {
        do {
            async let cachedCurrent = weatherService.fetchWeather(
                latitude: latitude,
                longitude: longitude,
                forceRefresh: false
            )
            async let cachedForecast = weatherService.fetchForecast(
                latitude: latitude,
                longitude: longitude,
                forceRefresh: false
            )
            applyState(weather: try await cachedCurrent, forecast: try await cachedForecast)
            onUpdate?()

            do {
                async let freshCurrent = weatherService.fetchWeather(
                    latitude: latitude,
                    longitude: longitude,
                    forceRefresh: true
                )
                async let freshForecast = weatherService.fetchForecast(
                    latitude: latitude,
                    longitude: longitude,
                    forceRefresh: true
                )
                applyState(weather: try await freshCurrent, forecast: try await freshForecast)
                onUpdate?()
            } catch {
                // Если сеть недоступна, остаёмся на уже показанном кэше.
            }
        } catch {
            onError?("Ошибка загрузки погоды")
        }
    }

    private func applyState(
        weather: Weather,
        forecast: (daily: [DailyForecast], hourly: [HourlyForecast])
    ) {
        self.weather = weather
        allDailyForecast = forecast.daily
        allHourlyForecast = forecast.hourly
        dailyForecast = Array(allDailyForecast.prefix(displayedDaysCount))
        hourlyForecast = allHourlyForecast
    }

    // MARK: - Computed

    var cityName: String {
        weather?.city ?? "Текущая локация"
    }

    var temperatureText: String {
        guard let temp = weather?.temperature else { return "—" }
        return "\(temp)°C"
    }

    var descriptionText: String {
        weather?.description ?? "Загрузка прогноза..."
    }
}
