//
//  GeocoderService.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/8/26.
//

import CoreLocation

protocol LocationServiceProtocol: AnyObject {
    var onLocationUpdate: ((CLLocationCoordinate2D) -> Void)? { get set }
    var onError: ((Error) -> Void)? { get set }

    func requestPermission(completion: @escaping (Bool) -> Void)
    func requestLocation()
    func startUpdatingLocation()
    func stopUpdatingLocation()
}

extension LocationServiceProtocol {
    func startUpdatingLocation() {}
    func stopUpdatingLocation() {}
}
