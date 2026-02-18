//
//  LocationService.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/11/26.
//

import Foundation
import CoreLocation

final class LocationService: NSObject, LocationServiceProtocol {

    // MARK: - Singleton

    static let shared = LocationService()

    private let locationManager = CLLocationManager()

    private var permissionCompletion: ((Bool) -> Void)?

    var onLocationUpdate: ((CLLocationCoordinate2D) -> Void)?
    var onError: ((Error) -> Void)?

    private override init() {
        super.init()
        locationManager.delegate = self
    }

    // MARK: - Permission

    func requestPermission(completion: @escaping (Bool) -> Void) {
        switch locationManager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            completion(true)
        case .denied, .restricted:
            completion(false)
        case .notDetermined:
            permissionCompletion = completion
            locationManager.requestWhenInUseAuthorization()
        @unknown default:
            completion(false)
        }
    }

    // MARK: - Location

    func requestLocation() {
        switch locationManager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.requestLocation()
        case .notDetermined:
            requestPermission { [weak self] granted in
                guard granted else {
                    self?.onError?(LocationServiceError.permissionDenied)
                    return
                }
                self?.locationManager.requestLocation()
            }
        case .denied, .restricted:
            onError?(LocationServiceError.permissionDenied)
        @unknown default:
            onError?(LocationServiceError.permissionDenied)
        }
    }

    func startUpdatingLocation() {
        switch locationManager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.startUpdatingLocation()
        case .notDetermined:
            requestPermission { [weak self] granted in
                guard granted else {
                    self?.onError?(LocationServiceError.permissionDenied)
                    return
                }
                self?.locationManager.startUpdatingLocation()
            }
        case .denied, .restricted:
            onError?(LocationServiceError.permissionDenied)
        @unknown default:
            onError?(LocationServiceError.permissionDenied)
        }
    }

    func stopUpdatingLocation() {
        locationManager.stopUpdatingLocation()
    }
}

// MARK: - CLLocationManagerDelegate

extension LocationService: CLLocationManagerDelegate {

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            permissionCompletion?(true)
        case .denied, .restricted:
            permissionCompletion?(false)
        case .notDetermined:
            break
        @unknown default:
            permissionCompletion?(false)
        }

        permissionCompletion = nil
    }

    func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        guard let location = locations.first else { return }
        onLocationUpdate?(location.coordinate)
    }

    func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        onError?(error)
    }
}

private enum LocationServiceError: LocalizedError {
    case permissionDenied

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Доступ к геолокации не предоставлен"
        }
    }
}
