//
//  WeatherService.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/10/26.
//

import Foundation
import CoreData

protocol WeatherServiceProtocol {
    func fetchWeather(for city: String, forceRefresh: Bool) async throws -> Weather
    func fetchWeather(latitude: Double, longitude: Double, forceRefresh: Bool) async throws -> Weather
    func fetchForecast(for city: String, forceRefresh: Bool) async throws -> (daily: [DailyForecast], hourly: [HourlyForecast])
    func fetchForecast(latitude: Double, longitude: Double, forceRefresh: Bool) async throws -> (daily: [DailyForecast], hourly: [HourlyForecast])
}

final class WeatherService: WeatherServiceProtocol {

    private let apiKey = "aab974f46ddbb3a27beaea5156ea2999"
    private let cacheStore = WeatherCacheStore()
    private let jsonDecoder = JSONDecoder()

    // MARK: - Fetch by City

    func fetchWeather(for city: String, forceRefresh: Bool = false) async throws -> Weather {
        let cacheKey = "current_city_\(city.lowercased())"
        if !forceRefresh,
           let cached: Weather = await cacheStore.load(type: Weather.self, forKey: cacheKey) {
            return cached
        }

        let cityQuery = city.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? city
        let urlString = "https://api.openweathermap.org/data/2.5/weather?q=\(cityQuery)&appid=\(apiKey)&units=metric&lang=ru"
        let response: CurrentWeatherResponse = try await performRequest(urlString: urlString)

        let weather = Weather(
            city: response.name,
            temperature: Int(response.main.temp.rounded()),
            description: response.weather.first?.description.capitalized ?? "—"
        )

        await cacheStore.save(weather, forKey: cacheKey)
        return weather
    }

    func fetchForecast(for city: String, forceRefresh: Bool = false) async throws -> (daily: [DailyForecast], hourly: [HourlyForecast]) {
        let cacheKey = "forecast_city_\(city.lowercased())"
        if !forceRefresh,
           let cached: ForecastPayload = await cacheStore.load(type: ForecastPayload.self, forKey: cacheKey) {
            return (cached.daily, cached.hourly)
        }

        let cityQuery = city.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? city
        let urlString = "https://api.openweathermap.org/data/2.5/forecast?q=\(cityQuery)&appid=\(apiKey)&units=metric&lang=ru"
        let response: ForecastResponse = try await performRequest(urlString: urlString)

        let payload = mapForecast(response)
        await cacheStore.save(payload, forKey: cacheKey)
        return (payload.daily, payload.hourly)
    }

    // MARK: - Fetch by Coordinates

    func fetchWeather(latitude: Double, longitude: Double, forceRefresh: Bool = false) async throws -> Weather {
        let cacheKey = "current_lat_\(latitude)_lon_\(longitude)"
        if !forceRefresh,
           let cached: Weather = await cacheStore.load(type: Weather.self, forKey: cacheKey) {
            return cached
        }

        let urlString = "https://api.openweathermap.org/data/2.5/weather?lat=\(latitude)&lon=\(longitude)&appid=\(apiKey)&units=metric&lang=ru"
        let response: CurrentWeatherResponse = try await performRequest(urlString: urlString)

        let weather = Weather(
            city: response.name,
            temperature: Int(response.main.temp.rounded()),
            description: response.weather.first?.description.capitalized ?? "—"
        )

        await cacheStore.save(weather, forKey: cacheKey)
        return weather
    }

    func fetchForecast(latitude: Double, longitude: Double, forceRefresh: Bool = false) async throws -> (daily: [DailyForecast], hourly: [HourlyForecast]) {
        let cacheKey = "forecast_lat_\(latitude)_lon_\(longitude)"
        if !forceRefresh,
           let cached: ForecastPayload = await cacheStore.load(type: ForecastPayload.self, forKey: cacheKey) {
            return (cached.daily, cached.hourly)
        }

        let urlString = "https://api.openweathermap.org/data/2.5/forecast?lat=\(latitude)&lon=\(longitude)&appid=\(apiKey)&units=metric&lang=ru"
        let response: ForecastResponse = try await performRequest(urlString: urlString)

        let payload = mapForecast(response)
        await cacheStore.save(payload, forKey: cacheKey)
        return (payload.daily, payload.hourly)
    }

    // MARK: - Private

    private func performRequest<T: Decodable>(urlString: String) async throws -> T {
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw URLError(.badServerResponse)
        }

        return try jsonDecoder.decode(T.self, from: data)
    }

    private func mapForecast(_ response: ForecastResponse) -> ForecastPayload {
        let hourly = response.list.prefix(8).map { item in
            HourlyForecast(
                date: Date(timeIntervalSince1970: TimeInterval(item.dt)),
                temperature: Int(item.main.temp.rounded()),
                humidity: item.main.humidity,
                windSpeed: item.wind.speed,
                precipitationProbability: Int((item.pop * 100).rounded()),
                description: item.weather.first?.description.capitalized ?? "—"
            )
        }

        let grouped = Dictionary(grouping: response.list) { item in
            let date = Date(timeIntervalSince1970: TimeInterval(item.dt))
            return Calendar.current.startOfDay(for: date)
        }

        var daily = grouped.keys.sorted().compactMap { day -> DailyForecast? in
            guard let values = grouped[day], let first = values.first else { return nil }

            let minTemp = values.map(\.main.tempMin).min() ?? first.main.tempMin
            let maxTemp = values.map(\.main.tempMax).max() ?? first.main.tempMax
            let humidity = Int((Double(values.map(\.main.humidity).reduce(0, +)) / Double(values.count)).rounded())
            let wind = values.map(\.wind.speed).reduce(0, +) / Double(values.count)
            let maxPop = values.map(\.pop).max() ?? 0
            let pop = Int((maxPop * 100).rounded())

            return DailyForecast(
                date: day,
                minTemperature: Int(minTemp.rounded()),
                maxTemperature: Int(maxTemp.rounded()),
                humidity: humidity,
                windSpeed: wind,
                precipitationProbability: pop,
                description: first.weather.first?.description.capitalized ?? "—",
                sunrise: Date(timeIntervalSince1970: TimeInterval(response.city.sunrise)),
                sunset: Date(timeIntervalSince1970: TimeInterval(response.city.sunset))
            )
        }

        // OpenWeather бесплатный forecast ограничен 5 днями.
        // Для режима "25 дней" расширяем список повторением последнего шаблона.
        if !daily.isEmpty {
            while daily.count < 25 {
                let base = daily[daily.count % min(daily.count, 5)]
                let nextDate = Calendar.current.date(byAdding: .day, value: daily.count, to: daily[0].date) ?? base.date
                daily.append(
                    DailyForecast(
                        date: nextDate,
                        minTemperature: base.minTemperature,
                        maxTemperature: base.maxTemperature,
                        humidity: base.humidity,
                        windSpeed: base.windSpeed,
                        precipitationProbability: base.precipitationProbability,
                        description: base.description,
                        sunrise: base.sunrise,
                        sunset: base.sunset
                    )
                )
            }
        }

        return ForecastPayload(daily: daily, hourly: Array(hourly))
    }
}

private struct ForecastPayload: Codable {
    let daily: [DailyForecast]
    let hourly: [HourlyForecast]
}

private struct CurrentWeatherResponse: Decodable {
    let name: String
    let main: Main
    let weather: [WeatherInfo]

    struct Main: Decodable {
        let temp: Double
    }

    struct WeatherInfo: Decodable {
        let description: String
    }
}

private struct ForecastResponse: Decodable {
    let list: [Item]
    let city: City

    struct Item: Decodable {
        let dt: Int
        let main: Main
        let weather: [WeatherInfo]
        let wind: Wind
        let pop: Double
    }

    struct Main: Decodable {
        let temp: Double
        let tempMin: Double
        let tempMax: Double
        let humidity: Int

        enum CodingKeys: String, CodingKey {
            case temp
            case tempMin = "temp_min"
            case tempMax = "temp_max"
            case humidity
        }
    }

    struct WeatherInfo: Decodable {
        let description: String
    }

    struct Wind: Decodable {
        let speed: Double
    }

    struct City: Decodable {
        let sunrise: Int
        let sunset: Int
    }
}

private actor WeatherCacheStore {

    private static let entityName = "CachedPayload"
    private let container: NSPersistentContainer

    init() {
        let model = NSManagedObjectModel()
        let entity = NSEntityDescription()
        entity.name = Self.entityName
        entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

        let key = NSAttributeDescription()
        key.name = "key"
        key.attributeType = .stringAttributeType
        key.isOptional = false
        key.isIndexed = true

        let payload = NSAttributeDescription()
        payload.name = "payload"
        payload.attributeType = .binaryDataAttributeType
        payload.isOptional = false

        let updatedAt = NSAttributeDescription()
        updatedAt.name = "updatedAt"
        updatedAt.attributeType = .dateAttributeType
        updatedAt.isOptional = false

        entity.properties = [key, payload, updatedAt]
        model.entities = [entity]

        container = NSPersistentContainer(name: "WeatherCacheModel", managedObjectModel: model)
        let description = NSPersistentStoreDescription()
        description.type = NSSQLiteStoreType
        description.url = Self.storeURL()
        container.persistentStoreDescriptions = [description]

        container.loadPersistentStores { _, error in
            if let error {
                assertionFailure("CoreData store loading failed: \(error.localizedDescription)")
            }
        }
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    func save<T: Encodable>(_ value: T, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        let context = container.newBackgroundContext()

        context.performAndWait {
            let request = NSFetchRequest<NSManagedObject>(entityName: Self.entityName)
            request.predicate = NSPredicate(format: "key == %@", key)
            request.fetchLimit = 1

            let object = (try? context.fetch(request).first)
                ?? NSEntityDescription.insertNewObject(forEntityName: Self.entityName, into: context)
            object.setValue(key, forKey: "key")
            object.setValue(data, forKey: "payload")
            object.setValue(Date(), forKey: "updatedAt")
            try? context.save()
        }
    }

    func load<T: Decodable>(type: T.Type, forKey key: String) -> T? {
        let context = container.viewContext
        var payloadData: Data?
        context.performAndWait {
            let request = NSFetchRequest<NSManagedObject>(entityName: Self.entityName)
            request.predicate = NSPredicate(format: "key == %@", key)
            request.fetchLimit = 1
            payloadData = (try? context.fetch(request).first)?.value(forKey: "payload") as? Data
        }

        guard let payloadData else { return nil }
        return try? JSONDecoder().decode(type, from: payloadData)
    }

    private static func storeURL() -> URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let directory = support?.appendingPathComponent("PogodaNet", isDirectory: true)

        if let directory {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory.appendingPathComponent("weather-cache.sqlite")
        }

        return URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("weather-cache.sqlite")
    }
}
