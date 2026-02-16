//
//  Weather.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/10/26.
//

import Foundation

struct Weather: Codable {
    let city: String
    let temperature: Int
    let description: String
}

struct DailyForecast: Codable {
    let date: Date
    let minTemperature: Int
    let maxTemperature: Int
    let humidity: Int
    let windSpeed: Double
    let precipitationProbability: Int
    let description: String
    let sunrise: Date?
    let sunset: Date?
}

struct HourlyForecast: Codable {
    let date: Date
    let temperature: Int
    let humidity: Int
    let windSpeed: Double
    let precipitationProbability: Int
    let description: String
}

enum ForecastSettings {
    static let daysCountKey = "forecast_days_count"
    static let daysChangedNotification = Notification.Name("forecast_days_changed")
    static let defaultDaysCount = 7
    static let temperatureUnitKey = "settings_temperature_unit"
    static let windSpeedUnitKey = "settings_wind_speed_unit"
    static let timeFormatKey = "settings_time_format"
    static let notificationsEnabledKey = "settings_notifications_enabled"
}
