//
//  MapViewController.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/18/26.
//

import UIKit
import MapKit
import CoreLocation

final class MapViewController: UIViewController {

    // MARK: - UI

    private let mapView = MKMapView()
    private let controlsContainer = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let routeButton = UIButton(type: .system)
    private let clearButton = UIButton(type: .system)
    private let hintLabel = UILabel()

    // MARK: - State

    private let locationService = LocationService.shared
    private var userCoordinate: CLLocationCoordinate2D?
    private var destinationAnnotation: MKPointAnnotation?
    private var userAnnotations: [MKPointAnnotation] = []
    private var activeDirections: MKDirections?
    private var hasCenteredOnUser = false

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()

        title = "Карта"
        view.backgroundColor = .systemBackground

        setupMapView()
        setupControls()
        setupHint()
        setupGesture()
        configureMapAppearance()
        requestLocationAccess()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        locationService.startUpdatingLocation()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        activeDirections?.cancel()
        locationService.stopUpdatingLocation()
    }

    // MARK: - Setup

    private func setupMapView() {
        mapView.translatesAutoresizingMaskIntoConstraints = false
        mapView.delegate = self
        view.addSubview(mapView)

        NSLayoutConstraint.activate([
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func setupControls() {
        controlsContainer.translatesAutoresizingMaskIntoConstraints = false
        controlsContainer.layer.cornerRadius = 14
        controlsContainer.clipsToBounds = true

        routeButton.setTitle("Построить маршрут", for: .normal)
        routeButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        routeButton.tintColor = .white
        routeButton.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        routeButton.layer.cornerRadius = 10
        routeButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        routeButton.addTarget(self, action: #selector(buildRouteTapped), for: .touchUpInside)
        routeButton.isEnabled = false
        routeButton.alpha = 0.6

        clearButton.setTitle("Сбросить", for: .normal)
        clearButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        clearButton.tintColor = .white
        clearButton.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        clearButton.layer.cornerRadius = 10
        clearButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        clearButton.addTarget(self, action: #selector(clearTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [routeButton, clearButton])
        stack.axis = .horizontal
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        controlsContainer.contentView.addSubview(stack)
        view.addSubview(controlsContainer)

        NSLayoutConstraint.activate([
            controlsContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            controlsContainer.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),
            controlsContainer.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),

            stack.leadingAnchor.constraint(equalTo: controlsContainer.contentView.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: controlsContainer.contentView.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: controlsContainer.contentView.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: controlsContainer.contentView.bottomAnchor, constant: -12)
        ])
    }

    private func setupHint() {
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        hintLabel.text = "Долгое нажатие ставит точку маршрута"
        hintLabel.textColor = .white
        hintLabel.font = .systemFont(ofSize: 13, weight: .medium)
        hintLabel.numberOfLines = 2
        hintLabel.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        hintLabel.layer.cornerRadius = 10
        hintLabel.clipsToBounds = true
        hintLabel.textAlignment = .center

        view.addSubview(hintLabel)

        NSLayoutConstraint.activate([
            hintLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hintLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            hintLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            hintLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20)
        ])
    }

    private func setupGesture() {
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.45
        mapView.addGestureRecognizer(longPress)
    }

    private func configureMapAppearance() {
        mapView.mapType = .mutedStandard
        mapView.isPitchEnabled = true
        mapView.isRotateEnabled = true
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.showsBuildings = true
        mapView.showsTraffic = true
        mapView.pointOfInterestFilter = .includingAll
        mapView.showsUserLocation = true
        mapView.userTrackingMode = .follow
    }

    private func requestLocationAccess() {
        locationService.requestPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }
                if granted {
                    self.mapView.showsUserLocation = true
                    self.locationService.onLocationUpdate = { [weak self] coordinate in
                        self?.userCoordinate = coordinate
                        self?.centerMapIfNeeded(on: coordinate)
                        self?.updateRouteButtonState()
                    }
                    self.locationService.onError = { [weak self] error in
                        self?.showAlert(title: "Ошибка", message: error.localizedDescription)
                    }
                    self.locationService.requestLocation()
                    self.locationService.startUpdatingLocation()
                } else {
                    self.showAlert(
                        title: "Нет доступа к геолокации",
                        message: "Разрешите доступ к геолокации в настройках, чтобы строить маршрут."
                    )
                }
            }
        }
    }

    // MARK: - Actions

    @objc private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began else { return }
        let point = recognizer.location(in: mapView)
        let coordinate = mapView.convert(point, toCoordinateFrom: mapView)
        setDestination(coordinate)
    }

    @objc private func buildRouteTapped() {
        buildRoute()
    }

    @objc private func clearTapped() {
        removeAllUserAnnotations()
        mapView.removeOverlays(mapView.overlays)
        updateRouteButtonState()
    }

    // MARK: - Routing

    private func setDestination(_ coordinate: CLLocationCoordinate2D) {
        let annotation = MKPointAnnotation()
        annotation.coordinate = coordinate
        annotation.title = "Точка назначения"
        destinationAnnotation = annotation
        userAnnotations.append(annotation)
        mapView.addAnnotation(annotation)

        updateRouteButtonState()
        mapView.setCenter(coordinate, animated: true)
    }

    private func buildRoute() {
        guard let destinationAnnotation else {
            return
        }

        mapView.removeOverlays(mapView.overlays)
        activeDirections?.cancel()

        let request = MKDirections.Request()
        request.transportType = .automobile
        request.requestsAlternateRoutes = false
        if let userCoordinate {
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: userCoordinate))
        } else {
            request.source = MKMapItem.forCurrentLocation()
        }
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destinationAnnotation.coordinate))

        let directions = MKDirections(request: request)
        activeDirections = directions
        directions.calculate { [weak self] response, error in
            guard let self else { return }

            if let error {
                if let urlError = error as? URLError, urlError.code == .cannotFindHost {
                    self.drawFallbackRoute()
                    self.showAlert(
                        title: "Маршрут не найден",
                        message: "Нет подключения к сети. Показан прямой маршрут."
                    )
                } else {
                    self.showAlert(title: "Маршрут не найден", message: error.localizedDescription)
                }
                return
            }

            guard let route = response?.routes.first else {
                self.drawFallbackRoute()
                self.showAlert(title: "Маршрут не найден", message: "Не удалось построить маршрут. Показан прямой маршрут.")
                return
            }

            self.mapView.addOverlay(route.polyline)
            self.mapView.setVisibleMapRect(
                route.polyline.boundingMapRect,
                edgePadding: UIEdgeInsets(top: 120, left: 40, bottom: 120, right: 40),
                animated: true
            )
        }
    }

    private func drawFallbackRoute() {
        guard let userCoordinate, let destination = destinationAnnotation?.coordinate else {
            return
        }
        let points = [userCoordinate, destination]
        let polyline = MKPolyline(coordinates: points, count: points.count)
        mapView.addOverlay(polyline)
        mapView.setVisibleMapRect(
            polyline.boundingMapRect,
            edgePadding: UIEdgeInsets(top: 120, left: 40, bottom: 120, right: 40),
            animated: true
        )
    }

    private func removeAllUserAnnotations() {
        guard !userAnnotations.isEmpty else { return }
        mapView.removeAnnotations(userAnnotations)
        userAnnotations.removeAll()
        destinationAnnotation = nil
    }

    private func updateRouteButtonState() {
        let isEnabled = destinationAnnotation != nil && userCoordinate != nil
        routeButton.isEnabled = isEnabled
        routeButton.alpha = isEnabled ? 1.0 : 0.6
    }

    private func centerMapIfNeeded(on coordinate: CLLocationCoordinate2D) {
        guard !hasCenteredOnUser else { return }
        hasCenteredOnUser = true
        let region = MKCoordinateRegion(
            center: coordinate,
            latitudinalMeters: 1200,
            longitudinalMeters: 1200
        )
        mapView.setRegion(region, animated: true)
    }

    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "ОК", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - MKMapViewDelegate

extension MapViewController: MKMapViewDelegate {

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let polyline = overlay as? MKPolyline {
            let renderer = MKPolylineRenderer(polyline: polyline)
            renderer.strokeColor = UIColor.systemBlue.withAlphaComponent(0.85)
            renderer.lineWidth = 5
            renderer.lineCap = .round
            return renderer
        }
        return MKOverlayRenderer(overlay: overlay)
    }

    func mapView(_ mapView: MKMapView, didUpdate userLocation: MKUserLocation) {
        guard CLLocationCoordinate2DIsValid(userLocation.coordinate) else { return }
        if userCoordinate == nil {
            userCoordinate = userLocation.coordinate
        }
        centerMapIfNeeded(on: userLocation.coordinate)
        updateRouteButtonState()
    }
}
