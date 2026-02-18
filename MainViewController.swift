
//  MainViewController.swift
//  Pogoda Net
//
//  Created by MAXIM GORNOSTAEV on 2/9/26.
//

import UIKit
import CoreLocation
import UserNotifications

final class MainViewController: UIViewController {

    // MARK: - UI

    private let pageViewController = UIPageViewController(
        transitionStyle: .scroll,
        navigationOrientation: .horizontal
    )

    private let pageControl = UIPageControl()
    private let gradientLayer = CAGradientLayer()
    private let menuOverlayView = UIView()
    private let menuPanelView = UIView()
    private let menuScrollView = UIScrollView()
    private let menuContentStack = UIStackView()
    private let forecastButtonsContainer = UIView()
    private let dayModeButton = UIButton(type: .system)
    private let longModeButton = UIButton(type: .system)
    private let citiesStack = UIStackView()
    private let editSwitch = UISwitch()
    private let notificationsSwitch = UISwitch()
    private var menuLeadingConstraint: NSLayoutConstraint?
    private var isMenuVisible = false
    private var cityRowContainers: [UIView] = []

    // MARK: - Data

    private let cityStorage: CityStorageProtocol
    private let geocoder = CLGeocoder()
    private var cities: [String] = []
    private var pages: [UIViewController] = []
    private var currentIndex: Int = 0

    // MARK: - Init

    init(cityStorage: CityStorageProtocol = CityStorage()) {
        self.cityStorage = cityStorage
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()

        setupBackground()
        title = "Погода"

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .add,
            target: self,
            action: #selector(addCityTapped)
        )
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: Self.assetImage("icon_menu") ?? UIImage(systemName: "line.3.horizontal"),
            style: .plain,
            target: self,
            action: #selector(toggleMenu)
        )
        navigationController?.navigationBar.tintColor = .white
        navigationController?.navigationBar.titleTextAttributes = [.foregroundColor: UIColor.white]
        navigationController?.navigationBar.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        navigationController?.navigationBar.barTintColor = UIColor(red: 0.11, green: 0.20, blue: 0.57, alpha: 1)

        setupPageViewController()
        setupPageControl()
        setupSlideMenu()

        loadCities()
        showPage(at: 0, animated: false)
        refreshMenuState()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradientLayer.frame = view.bounds
    }

    // MARK: - Setup

    private func setupPageViewController() {
        addChild(pageViewController)
        view.addSubview(pageViewController.view)

        pageViewController.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            pageViewController.view.topAnchor.constraint(equalTo: view.topAnchor),
            pageViewController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            pageViewController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pageViewController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        pageViewController.didMove(toParent: self)

        pageViewController.dataSource = self
        pageViewController.delegate = self
    }

    private func setupPageControl() {
        pageControl.currentPageIndicatorTintColor = .white
        pageControl.pageIndicatorTintColor = UIColor.white.withAlphaComponent(0.35)
        pageControl.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(pageControl)

        NSLayoutConstraint.activate([
            pageControl.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -12
            ),
            pageControl.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
    }

    private func setupBackground() {
        gradientLayer.colors = [
            UIColor(red: 0.09, green: 0.20, blue: 0.58, alpha: 1).cgColor,
            UIColor(red: 0.10, green: 0.60, blue: 0.81, alpha: 1).cgColor
        ]
        gradientLayer.startPoint = CGPoint(x: 0.2, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.8, y: 1)
        view.layer.insertSublayer(gradientLayer, at: 0)
    }

    // MARK: - Data

    private func loadCities() {
        cities = cityStorage.loadCities()
        pageControl.numberOfPages = cities.count + 1 // + текущая локация
        pages = makePages()
        rebuildMenuCities()
    }

    // MARK: - Factory

    private func makePages() -> [UIViewController] {
        var result: [UIViewController] = []
        let status = CLLocationManager().authorizationStatus
        if status == .denied || status == .restricted {
            result.append(EmptyLocationViewController())
        } else {
            let currentLocationVM = CurrentLocationWeatherViewModel()
            result.append(CityWeatherViewController(viewModel: currentLocationVM))
        }

        for city in cities {
            let vm = CityWeatherViewModel(city: city)
            result.append(CityWeatherViewController(viewModel: vm))
        }

        return result
    }

    // MARK: - Navigation

    private func showPage(at index: Int, animated: Bool = true) {

        guard index >= 0,
              index < cities.count + 1 else { return }

        let direction: UIPageViewController.NavigationDirection =
            index >= currentIndex ? .forward : .reverse

        let vc = pages[index]

        pageViewController.setViewControllers(
            [vc],
            direction: direction,
            animated: animated
        )

        currentIndex = index
        pageControl.currentPage = index
    }

    // MARK: - Add City

    @objc private func addCityTapped() {

        let alert = UIAlertController(
            title: "Добавить город",
            message: nil,
            preferredStyle: .alert
        )

        alert.addTextField { $0.placeholder = "Введите город" }

        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))

        alert.addAction(UIAlertAction(title: "Добавить", style: .default) { [weak self] _ in
            guard
                let self,
                let city = alert.textFields?.first?.text?
                    .trimmingCharacters(in: .whitespaces),
                !city.isEmpty
            else { return }

            self.resolveAndAddCity(city)
        })

        present(alert, animated: true)
    }

    private func addCity(_ city: String) {

        cities.append(city)
        cityStorage.saveCities(cities)

        pageControl.numberOfPages = cities.count + 1
        pages = makePages()
        rebuildMenuCities()

        showPage(at: cities.count)
        closeMenu(animated: true)
    }

    private func resolveAndAddCity(_ query: String) {
        geocoder.geocodeAddressString(query) { [weak self] placemarks, error in
            guard let self else { return }

            if error != nil {
                self.showSimpleAlert(title: "Ошибка", message: "Не удалось найти город")
                return
            }

            let resolvedName = placemarks?.first?.locality
                ?? placemarks?.first?.name
                ?? query

            self.addCity(resolvedName)
        }
    }

    private func showSimpleAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "ОК", style: .default))
        present(alert, animated: true)
    }

    @objc private func toggleMenu() {
        isMenuVisible ? closeMenu(animated: true) : openMenu()
    }

    @objc private func overlayTapped() {
        closeMenu(animated: true)
    }

    @objc private func setDailyMode() {
        UserDefaults.standard.set(7, forKey: ForecastSettings.daysCountKey)
        NotificationCenter.default.post(name: ForecastSettings.daysChangedNotification, object: nil)
        refreshMenuState()
    }

    @objc private func setLongMode() {
        UserDefaults.standard.set(25, forKey: ForecastSettings.daysCountKey)
        NotificationCenter.default.post(name: ForecastSettings.daysChangedNotification, object: nil)
        refreshMenuState()
    }

    @objc private func cityMenuTapped(_ sender: UIButton) {
        showPage(at: sender.tag)
        closeMenu(animated: true)
    }

    private func setupSlideMenu() {
        menuOverlayView.translatesAutoresizingMaskIntoConstraints = false
        menuOverlayView.backgroundColor = UIColor(red: 0.18, green: 0.16, blue: 0.16, alpha: 0.70)
        menuOverlayView.alpha = 0
        menuOverlayView.isHidden = true
        menuOverlayView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(overlayTapped)))

        menuPanelView.translatesAutoresizingMaskIntoConstraints = false
        menuPanelView.backgroundColor = UIColor(red: 0.13, green: 0.31, blue: 0.78, alpha: 1)

        menuScrollView.translatesAutoresizingMaskIntoConstraints = false
        menuScrollView.showsVerticalScrollIndicator = false

        menuContentStack.axis = .vertical
        menuContentStack.spacing = 14
        menuContentStack.translatesAutoresizingMaskIntoConstraints = false

        citiesStack.axis = .vertical
        citiesStack.spacing = 0
        citiesStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(menuOverlayView)
        view.addSubview(menuPanelView)
        menuPanelView.addSubview(menuScrollView)
        menuScrollView.addSubview(menuContentStack)

        menuLeadingConstraint = menuPanelView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -300)

        NSLayoutConstraint.activate([
            menuOverlayView.topAnchor.constraint(equalTo: view.topAnchor),
            menuOverlayView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            menuOverlayView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            menuOverlayView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            menuPanelView.topAnchor.constraint(equalTo: view.topAnchor),
            menuPanelView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            menuPanelView.widthAnchor.constraint(equalToConstant: 300),
            menuLeadingConstraint ?? menuPanelView.leadingAnchor.constraint(equalTo: view.leadingAnchor),

            menuScrollView.topAnchor.constraint(equalTo: menuPanelView.safeAreaLayoutGuide.topAnchor, constant: 16),
            menuScrollView.leadingAnchor.constraint(equalTo: menuPanelView.leadingAnchor),
            menuScrollView.trailingAnchor.constraint(equalTo: menuPanelView.trailingAnchor),
            menuScrollView.bottomAnchor.constraint(equalTo: menuPanelView.bottomAnchor, constant: -20),

            menuContentStack.topAnchor.constraint(equalTo: menuScrollView.contentLayoutGuide.topAnchor),
            menuContentStack.leadingAnchor.constraint(equalTo: menuScrollView.frameLayoutGuide.leadingAnchor),
            menuContentStack.trailingAnchor.constraint(equalTo: menuScrollView.frameLayoutGuide.trailingAnchor),
            menuContentStack.bottomAnchor.constraint(equalTo: menuScrollView.contentLayoutGuide.bottomAnchor)
        ])

        let editRow = makeMenuRow(
            title: "Редактировать",
            symbol: "square.and.pencil",
            iconAssetName: "icon_edit",
            trailingView: editSwitch,
            showsSeparator: true
        )
        editSwitch.onTintColor = UIColor.white.withAlphaComponent(0.35)
        editSwitch.thumbTintColor = .white
        menuContentStack.addArrangedSubview(editRow)

        let notificationsRow = makeMenuRow(
            title: "Уведомления",
            symbol: "bell.badge",
            trailingView: notificationsSwitch,
            showsSeparator: true
        )
        notificationsSwitch.onTintColor = UIColor.white.withAlphaComponent(0.35)
        notificationsSwitch.thumbTintColor = .white
        notificationsSwitch.isOn = UserDefaults.standard.object(forKey: ForecastSettings.notificationsEnabledKey) == nil
            ? true
            : UserDefaults.standard.bool(forKey: ForecastSettings.notificationsEnabledKey)
        notificationsSwitch.addTarget(self, action: #selector(notificationsSwitchChanged(_:)), for: .valueChanged)
        menuContentStack.addArrangedSubview(notificationsRow)

        let settingsRow = makeMenuActionRow(
            title: "Настройки",
            symbol: "gearshape.fill",
            action: #selector(openSettingsFromMenu)
        )
        menuContentStack.addArrangedSubview(settingsRow)

        let mapRow = makeMenuActionRow(
            title: "Карта",
            symbol: "map",
            action: #selector(openMapFromMenu)
        )
        menuContentStack.addArrangedSubview(mapRow)

        let forecastTitle = UILabel()
        forecastTitle.text = "Ежедневный прогноз"
        forecastTitle.font = .systemFont(ofSize: 19, weight: .semibold)
        forecastTitle.textColor = .white
        menuContentStack.addArrangedSubview(makeMenuLabelContainer(forecastTitle))

        setupForecastButtons()
        let forecastButtonsWrap = UIView()
        forecastButtonsWrap.translatesAutoresizingMaskIntoConstraints = false
        forecastButtonsWrap.addSubview(forecastButtonsContainer)
        NSLayoutConstraint.activate([
            forecastButtonsContainer.topAnchor.constraint(equalTo: forecastButtonsWrap.topAnchor),
            forecastButtonsContainer.leadingAnchor.constraint(equalTo: forecastButtonsWrap.leadingAnchor, constant: 16),
            forecastButtonsContainer.trailingAnchor.constraint(equalTo: forecastButtonsWrap.trailingAnchor, constant: -16),
            forecastButtonsContainer.bottomAnchor.constraint(equalTo: forecastButtonsWrap.bottomAnchor)
        ])
        menuContentStack.addArrangedSubview(forecastButtonsWrap)

        let citiesTitle = UILabel()
        citiesTitle.text = "Города"
        citiesTitle.font = .systemFont(ofSize: 16, weight: .semibold)
        citiesTitle.textColor = UIColor.white.withAlphaComponent(0.9)
        menuContentStack.addArrangedSubview(makeMenuLabelContainer(citiesTitle))
        menuContentStack.addArrangedSubview(citiesStack)
    }

    private func setupForecastButtons() {
        forecastButtonsContainer.translatesAutoresizingMaskIntoConstraints = false
        forecastButtonsContainer.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        forecastButtonsContainer.layer.cornerRadius = 8
        forecastButtonsContainer.heightAnchor.constraint(equalToConstant: 38).isActive = true

        dayModeButton.setTitle("24 часа", for: .normal)
        longModeButton.setTitle("25 дней", for: .normal)
        [dayModeButton, longModeButton].forEach { button in
            button.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
            button.setTitleColor(.white, for: .normal)
            button.layer.cornerRadius = 6
            button.translatesAutoresizingMaskIntoConstraints = false
            forecastButtonsContainer.addSubview(button)
        }

        dayModeButton.addTarget(self, action: #selector(setDailyMode), for: .touchUpInside)
        longModeButton.addTarget(self, action: #selector(setLongMode), for: .touchUpInside)

        NSLayoutConstraint.activate([
            dayModeButton.topAnchor.constraint(equalTo: forecastButtonsContainer.topAnchor, constant: 4),
            dayModeButton.leadingAnchor.constraint(equalTo: forecastButtonsContainer.leadingAnchor, constant: 4),
            dayModeButton.bottomAnchor.constraint(equalTo: forecastButtonsContainer.bottomAnchor, constant: -4),

            longModeButton.topAnchor.constraint(equalTo: forecastButtonsContainer.topAnchor, constant: 4),
            longModeButton.leadingAnchor.constraint(equalTo: dayModeButton.trailingAnchor, constant: 6),
            longModeButton.trailingAnchor.constraint(equalTo: forecastButtonsContainer.trailingAnchor, constant: -4),
            longModeButton.widthAnchor.constraint(equalTo: dayModeButton.widthAnchor),
            longModeButton.bottomAnchor.constraint(equalTo: forecastButtonsContainer.bottomAnchor, constant: -4)
        ])
    }

    private func rebuildMenuCities() {
        citiesStack.arrangedSubviews.forEach {
            citiesStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        cityRowContainers.removeAll()

        let names = ["Местоположение"] + cities
        for (index, name) in names.enumerated() {
            let row = makeCityRow(title: name, index: index, isLast: index == names.count - 1)
            citiesStack.addArrangedSubview(row)
        }

        refreshMenuState()
    }

    private func refreshMenuState() {
        let isDay = currentForecastDaysCount == 7
        dayModeButton.backgroundColor = isDay ? UIColor.white.withAlphaComponent(0.30) : .clear
        longModeButton.backgroundColor = isDay ? .clear : UIColor.white.withAlphaComponent(0.30)

        for (index, row) in cityRowContainers.enumerated() {
            row.backgroundColor = index == currentIndex
                ? UIColor.white.withAlphaComponent(0.22)
                : UIColor.clear
        }
    }

    private var currentForecastDaysCount: Int {
        let value = UserDefaults.standard.integer(forKey: ForecastSettings.daysCountKey)
        return value == 0 ? ForecastSettings.defaultDaysCount : value
    }

    private func makeCityRow(title: String, index: Int, isLast: Bool) -> UIView {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: 52).isActive = true

        let button = UIButton(type: .system)
        button.tag = index
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(cityMenuTapped(_:)), for: .touchUpInside)
        row.addSubview(button)

        let iconConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        let iconImage = index == 0
            ? (Self.assetImage("icon_location") ?? UIImage(systemName: "location", withConfiguration: iconConfig))
            : UIImage(systemName: "building.2", withConfiguration: iconConfig)
        let iconView = UIImageView(image: iconImage)
        iconView.tintColor = .white
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.widthAnchor.constraint(equalToConstant: 20).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 20).isActive = true

        let label = UILabel()
        label.text = title
        label.textColor = .white
        label.font = .systemFont(ofSize: 17, weight: .medium)
        label.translatesAutoresizingMaskIntoConstraints = false

        let chevronConfig = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let chevronImage = Self.assetImage("icon_next") ?? UIImage(systemName: "chevron.right", withConfiguration: chevronConfig)
        let chevronView = UIImageView(image: chevronImage)
        chevronView.tintColor = UIColor.white.withAlphaComponent(0.62)
        chevronView.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(iconView)
        row.addSubview(label)
        row.addSubview(chevronView)

        NSLayoutConstraint.activate([
            button.topAnchor.constraint(equalTo: row.topAnchor),
            button.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            button.bottomAnchor.constraint(equalTo: row.bottomAnchor),

            iconView.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            iconView.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            chevronView.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
            chevronView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            chevronView.widthAnchor.constraint(equalToConstant: 12),
            chevronView.heightAnchor.constraint(equalToConstant: 12),

            label.trailingAnchor.constraint(lessThanOrEqualTo: chevronView.leadingAnchor, constant: -12)
        ])

        if !isLast {
            let separator = makeMenuSeparator()
            row.addSubview(separator)
            NSLayoutConstraint.activate([
                separator.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
                separator.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
                separator.bottomAnchor.constraint(equalTo: row.bottomAnchor)
            ])
        }

        cityRowContainers.append(row)
        return row
    }

    private func makeMenuLabelContainer(_ label: UILabel) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -2)
        ])
        return container
    }

    private func makeMenuSeparator() -> UIView {
        let separator = UIView()
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.backgroundColor = UIColor.white.withAlphaComponent(0.24)
        separator.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale).isActive = true
        return separator
    }

    private func makeMenuRow(
        title: String,
        symbol: String,
        iconAssetName: String? = nil,
        trailingView: UIView? = nil,
        showsSeparator: Bool = false
    ) -> UIView {
        let rowContainer = UIView()
        rowContainer.translatesAutoresizingMaskIntoConstraints = false
        rowContainer.heightAnchor.constraint(equalToConstant: 52).isActive = true

        let iconConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        let iconImage = iconAssetName.flatMap(Self.assetImage) ?? UIImage(systemName: symbol, withConfiguration: iconConfig)
        let iconView = UIImageView(image: iconImage)
        iconView.tintColor = .white
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.widthAnchor.constraint(equalToConstant: 20).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 20).isActive = true

        let label = UILabel()
        label.text = title
        label.textColor = .white
        label.font = .systemFont(ofSize: 17, weight: .medium)

        var arranged: [UIView] = [iconView, label, UIView()]
        if let trailingView {
            trailingView.translatesAutoresizingMaskIntoConstraints = false
            arranged.append(trailingView)
        }

        let content = UIStackView(arrangedSubviews: arranged)
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 12
        content.translatesAutoresizingMaskIntoConstraints = false
        rowContainer.addSubview(content)

        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: rowContainer.leadingAnchor, constant: 18),
            content.trailingAnchor.constraint(equalTo: rowContainer.trailingAnchor, constant: -18),
            content.centerYAnchor.constraint(equalTo: rowContainer.centerYAnchor)
        ])

        if showsSeparator {
            let separator = makeMenuSeparator()
            rowContainer.addSubview(separator)
            NSLayoutConstraint.activate([
                separator.leadingAnchor.constraint(equalTo: rowContainer.leadingAnchor, constant: 18),
                separator.trailingAnchor.constraint(equalTo: rowContainer.trailingAnchor, constant: -18),
                separator.bottomAnchor.constraint(equalTo: rowContainer.bottomAnchor)
            ])
        }

        return rowContainer
    }

    private func makeMenuActionRow(
        title: String,
        symbol: String,
        iconAssetName: String? = nil,
        action: Selector
    ) -> UIView {
        let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevron.tintColor = UIColor.white.withAlphaComponent(0.72)
        chevron.contentMode = .scaleAspectFit
        chevron.widthAnchor.constraint(equalToConstant: 12).isActive = true
        chevron.heightAnchor.constraint(equalToConstant: 12).isActive = true

        let row = makeMenuRow(
            title: title,
            symbol: symbol,
            iconAssetName: iconAssetName,
            trailingView: chevron,
            showsSeparator: true
        )

        let tapButton = UIButton(type: .system)
        tapButton.translatesAutoresizingMaskIntoConstraints = false
        tapButton.backgroundColor = .clear
        tapButton.addTarget(self, action: action, for: .touchUpInside)
        row.addSubview(tapButton)
        NSLayoutConstraint.activate([
            tapButton.topAnchor.constraint(equalTo: row.topAnchor),
            tapButton.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            tapButton.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            tapButton.bottomAnchor.constraint(equalTo: row.bottomAnchor)
        ])
        return row
    }

    @objc private func openSettingsFromMenu() {
        closeMenu(animated: true)
        let controller = SettingsViewController()
        navigationController?.pushViewController(controller, animated: true)
    }

    @objc private func openMapFromMenu() {
        closeMenu(animated: true)
        let controller = MapViewController()
        navigationController?.pushViewController(controller, animated: true)
    }

    @objc private func notificationsSwitchChanged(_ sender: UISwitch) {
        UserDefaults.standard.set(sender.isOn, forKey: ForecastSettings.notificationsEnabledKey)
        guard sender.isOn else { return }

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            if !granted {
                DispatchQueue.main.async {
                    sender.setOn(false, animated: true)
                    UserDefaults.standard.set(false, forKey: ForecastSettings.notificationsEnabledKey)
                }
            }
        }
    }

    private func openMenu() {
        guard !isMenuVisible else { return }
        isMenuVisible = true
        refreshMenuState()
        menuOverlayView.isHidden = false
        view.bringSubviewToFront(menuOverlayView)
        view.bringSubviewToFront(menuPanelView)
        menuLeadingConstraint?.constant = 0

        UIView.animate(withDuration: 0.28, delay: 0, options: [.curveEaseOut]) {
            self.menuOverlayView.alpha = 1
            self.view.layoutIfNeeded()
        }
    }

    private func closeMenu(animated: Bool) {
        guard isMenuVisible else { return }
        isMenuVisible = false
        menuLeadingConstraint?.constant = -300

        let animations = {
            self.menuOverlayView.alpha = 0
            self.view.layoutIfNeeded()
        }
        let completion: (Bool) -> Void = { _ in
            self.menuOverlayView.isHidden = true
        }

        if animated {
            UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseIn], animations: animations, completion: completion)
        } else {
            animations()
            completion(true)
        }
    }

    private static func assetImage(_ name: String) -> UIImage? {
        UIImage(named: name)?.withRenderingMode(.alwaysTemplate)
    }
}

// MARK: - UIPageViewControllerDataSource

extension MainViewController: UIPageViewControllerDataSource {

    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerBefore viewController: UIViewController
    ) -> UIViewController? {

        guard let index = pages.firstIndex(where: { $0 === viewController }) else {
            return nil
        }
        guard index > 0 else { return nil }
        return pages[index - 1]
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerAfter viewController: UIViewController
    ) -> UIViewController? {

        guard let index = pages.firstIndex(where: { $0 === viewController }) else {
            return nil
        }
        guard index < pages.count - 1 else { return nil }
        return pages[index + 1]
    }
}

// MARK: - UIPageViewControllerDelegate

extension MainViewController: UIPageViewControllerDelegate {

    func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        guard completed,
              let visibleVC = pageViewController.viewControllers?.first
        else { return }

        guard let index = pages.firstIndex(where: { $0 === visibleVC }) else { return }
        currentIndex = index
        pageControl.currentPage = currentIndex
        refreshMenuState()
    }
}

final class EmptyLocationViewController: UIViewController {

    private let plusImageView = UIImageView(image: UIImage(systemName: "plus.circle"))
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private let gradientLayer = CAGradientLayer()

    override func viewDidLoad() {
        super.viewDidLoad()
        gradientLayer.colors = [
            UIColor(red: 0.09, green: 0.20, blue: 0.58, alpha: 1).cgColor,
            UIColor(red: 0.10, green: 0.60, blue: 0.81, alpha: 1).cgColor
        ]
        gradientLayer.startPoint = CGPoint(x: 0.2, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.8, y: 1)
        view.layer.insertSublayer(gradientLayer, at: 0)

        plusImageView.tintColor = UIColor.white.withAlphaComponent(0.9)
        plusImageView.contentMode = .scaleAspectFit
        plusImageView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = "Геолокация отключена"
        titleLabel.font = .systemFont(ofSize: 24, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        messageLabel.text = "Нажмите + в правом верхнем углу, чтобы добавить город"
        messageLabel.font = .systemFont(ofSize: 16, weight: .regular)
        messageLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center
        messageLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(plusImageView)
        view.addSubview(titleLabel)
        view.addSubview(messageLabel)

        NSLayoutConstraint.activate([
            plusImageView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            plusImageView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -70),
            plusImageView.widthAnchor.constraint(equalToConstant: 90),
            plusImageView.heightAnchor.constraint(equalToConstant: 90),

            titleLabel.topAnchor.constraint(equalTo: plusImageView.bottomAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            messageLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            messageLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            messageLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradientLayer.frame = view.bounds
    }
}

final class SettingsViewController: UIViewController {
    private enum TemperatureUnit: String { case c = "C", f = "F" }
    private enum WindUnit: String { case mi = "Mi", km = "Km" }
    private enum TimeFormat: String { case h12 = "12", h24 = "24" }
    private enum NotificationsState: String { case on = "On", off = "Off" }

    private let cardView = UIView()
    private let titleLabel = UILabel()
    private let installButton = UIButton(type: .system)
    private let cloudTopView = UIImageView(image: UIImage(named: "settings_cloud_top"))
    private let cloudMidView = UIImageView(image: UIImage(named: "settings_cloud_mid"))
    private let cloudBottomView = UIImageView(image: UIImage(named: "settings_cloud_bottom"))

    private let temperatureControl = OptionPairControl(left: "C", right: "F")
    private let windControl = OptionPairControl(left: "Mi", right: "Km")
    private let timeControl = OptionPairControl(left: "12", right: "24")
    private let notificationsControl = OptionPairControl(left: "On", right: "Off")

    private var temperatureUnit: TemperatureUnit = .c
    private var windUnit: WindUnit = .mi
    private var timeFormat: TimeFormat = .h24
    private var notificationsState: NotificationsState = .on

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.81, green: 0.83, blue: 0.88, alpha: 1)
        title = "Настройки"
        loadSavedSettings()
        setupUI()
        applyStateToControls()
    }

    private func setupUI() {
        [cloudTopView, cloudMidView, cloudBottomView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.contentMode = .scaleAspectFit
            view.addSubview($0)
        }

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = UIColor(red: 0.81, green: 0.83, blue: 0.88, alpha: 1)
        cardView.layer.cornerRadius = 6
        view.addSubview(cardView)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Настройки"
        titleLabel.font = .systemFont(ofSize: 17, weight: .bold)
        titleLabel.textColor = UIColor(red: 0.14, green: 0.14, blue: 0.13, alpha: 1)
        cardView.addSubview(titleLabel)

        let temperatureRow = makeSettingRow(title: "Температура", control: temperatureControl)
        let windRow = makeSettingRow(title: "Скорость ветра", control: windControl)
        let timeRow = makeSettingRow(title: "Формат времени", control: timeControl)
        let notificationsRow = makeSettingRow(title: "Уведомления", control: notificationsControl)

        let rowsStack = UIStackView(arrangedSubviews: [temperatureRow, windRow, timeRow, notificationsRow])
        rowsStack.axis = .vertical
        rowsStack.spacing = 20
        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(rowsStack)

        installButton.translatesAutoresizingMaskIntoConstraints = false
        installButton.setTitle("Установить", for: .normal)
        installButton.setTitleColor(.white, for: .normal)
        installButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        installButton.backgroundColor = UIColor(red: 0.97, green: 0.45, blue: 0.04, alpha: 1)
        installButton.layer.cornerRadius = 10
        installButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        cardView.addSubview(installButton)

        NSLayoutConstraint.activate([
            cloudTopView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            cloudTopView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -1),
            cloudTopView.widthAnchor.constraint(equalToConstant: 246),
            cloudTopView.heightAnchor.constraint(equalToConstant: 59),

            cloudMidView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 30),
            cloudMidView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            cloudMidView.widthAnchor.constraint(equalToConstant: 180),
            cloudMidView.heightAnchor.constraint(equalToConstant: 95),

            cloudBottomView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 50),
            cloudBottomView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            cloudBottomView.widthAnchor.constraint(equalToConstant: 217),
            cloudBottomView.heightAnchor.constraint(equalToConstant: 66),

            cardView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            cardView.heightAnchor.constraint(equalToConstant: 330),

            titleLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 28),
            titleLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: cardView.trailingAnchor, constant: -20),

            rowsStack.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 18),
            rowsStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 20),
            rowsStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -20),

            installButton.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 35),
            installButton.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -35),
            installButton.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -18),
            installButton.heightAnchor.constraint(equalToConstant: 40)
        ])

        temperatureControl.onValueChanged = { [weak self] isLeft in
            self?.temperatureUnit = isLeft ? .c : .f
        }
        windControl.onValueChanged = { [weak self] isLeft in
            self?.windUnit = isLeft ? .mi : .km
        }
        timeControl.onValueChanged = { [weak self] isLeft in
            self?.timeFormat = isLeft ? .h12 : .h24
        }
        notificationsControl.onValueChanged = { [weak self] isLeft in
            self?.notificationsState = isLeft ? .on : .off
        }
    }

    private func makeSettingRow(title: String, control: OptionPairControl) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.heightAnchor.constraint(equalToConstant: 30).isActive = true

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = title
        label.font = .systemFont(ofSize: 15, weight: .regular)
        label.textColor = UIColor(red: 0.52, green: 0.49, blue: 0.49, alpha: 1)

        control.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        container.addSubview(control)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),

            control.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            control.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            control.widthAnchor.constraint(equalToConstant: 80),
            control.heightAnchor.constraint(equalToConstant: 30),

            label.trailingAnchor.constraint(lessThanOrEqualTo: control.leadingAnchor, constant: -8)
        ])
        return container
    }

    private func loadSavedSettings() {
        if let raw = UserDefaults.standard.string(forKey: ForecastSettings.temperatureUnitKey),
           let value = TemperatureUnit(rawValue: raw) {
            temperatureUnit = value
        }
        if let raw = UserDefaults.standard.string(forKey: ForecastSettings.windSpeedUnitKey),
           let value = WindUnit(rawValue: raw) {
            windUnit = value
        }
        if let raw = UserDefaults.standard.string(forKey: ForecastSettings.timeFormatKey),
           let value = TimeFormat(rawValue: raw) {
            timeFormat = value
        }

        if UserDefaults.standard.object(forKey: ForecastSettings.notificationsEnabledKey) == nil {
            notificationsState = .on
        } else {
            notificationsState = UserDefaults.standard.bool(forKey: ForecastSettings.notificationsEnabledKey) ? .on : .off
        }
    }

    private func applyStateToControls() {
        temperatureControl.setLeftSelected(temperatureUnit == .c)
        windControl.setLeftSelected(windUnit == .mi)
        timeControl.setLeftSelected(timeFormat == .h12)
        notificationsControl.setLeftSelected(notificationsState == .on)
    }

    @objc private func saveTapped() {
        UserDefaults.standard.set(temperatureUnit.rawValue, forKey: ForecastSettings.temperatureUnitKey)
        UserDefaults.standard.set(windUnit.rawValue, forKey: ForecastSettings.windSpeedUnitKey)
        UserDefaults.standard.set(timeFormat.rawValue, forKey: ForecastSettings.timeFormatKey)
        UserDefaults.standard.set(notificationsState == .on, forKey: ForecastSettings.notificationsEnabledKey)

        if notificationsState == .on {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                if !granted {
                    UserDefaults.standard.set(false, forKey: ForecastSettings.notificationsEnabledKey)
                }
            }
        }

        NotificationCenter.default.post(name: ForecastSettings.daysChangedNotification, object: nil)
        navigationController?.popViewController(animated: true)
    }
}

private final class OptionPairControl: UIView {
    var onValueChanged: ((Bool) -> Void)?

    private let leftButton = UIButton(type: .system)
    private let rightButton = UIButton(type: .system)
    private var isLeftSelected = true

    init(left: String, right: String) {
        super.init(frame: .zero)
        setup(left: left, right: right)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setLeftSelected(_ selected: Bool) {
        isLeftSelected = selected
        applyStyle()
    }

    private func setup(left: String, right: String) {
        backgroundColor = .clear
        layer.cornerRadius = 6
        clipsToBounds = true

        [leftButton, rightButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            $0.addTarget(self, action: #selector(buttonTapped(_:)), for: .touchUpInside)
            addSubview($0)
        }

        leftButton.tag = 0
        rightButton.tag = 1
        leftButton.setTitle(left, for: .normal)
        rightButton.setTitle(right, for: .normal)

        NSLayoutConstraint.activate([
            leftButton.topAnchor.constraint(equalTo: topAnchor),
            leftButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            leftButton.bottomAnchor.constraint(equalTo: bottomAnchor),

            rightButton.topAnchor.constraint(equalTo: topAnchor),
            rightButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            rightButton.bottomAnchor.constraint(equalTo: bottomAnchor),

            leftButton.trailingAnchor.constraint(equalTo: rightButton.leadingAnchor),
            leftButton.widthAnchor.constraint(equalTo: rightButton.widthAnchor)
        ])

        applyStyle()
    }

    @objc private func buttonTapped(_ sender: UIButton) {
        let nextValue = sender.tag == 0
        guard nextValue != isLeftSelected else { return }
        isLeftSelected = nextValue
        applyStyle()
        onValueChanged?(isLeftSelected)
    }

    private func applyStyle() {
        let activeColor = UIColor(red: 0.16, green: 0.33, blue: 0.78, alpha: 1)
        let inactiveColor = UIColor(red: 0.92, green: 0.86, blue: 0.84, alpha: 1)
        let darkText = UIColor(red: 0.17, green: 0.17, blue: 0.15, alpha: 1)

        leftButton.backgroundColor = isLeftSelected ? activeColor : inactiveColor
        rightButton.backgroundColor = isLeftSelected ? inactiveColor : activeColor
        leftButton.setTitleColor(isLeftSelected ? .white : darkText, for: .normal)
        rightButton.setTitleColor(isLeftSelected ? darkText : .white, for: .normal)
    }
}
