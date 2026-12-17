import Foundation
import CoreLocation

public struct WeatherCityResult: Identifiable, Codable, Equatable, Sendable {
    public let id: Int
    public let name: String
    public let country: String?
    public let admin1: String?
    public let latitude: Double
    public let longitude: Double

    public var displayTitle: String {
        [name, admin1, country].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

public enum WeatherConditionKind: String, Codable, Equatable, Sendable {
    case sunny
    case cloudy
    case rainy
    case snowy
    case stormy

    public var catAnimationState: CatAnimationState {
        switch self {
        case .sunny: return .weatherSunny
        case .cloudy: return .idleSit
        case .rainy: return .weatherRainy
        case .snowy: return .weatherSnowy
        case .stormy: return .weatherStormy
        }
    }

    public var emoji: String {
        switch self {
        case .sunny: return "☀️"
        case .cloudy: return "⛅"
        case .rainy: return "🌧️"
        case .snowy: return "❄️"
        case .stormy: return "⛈️"
        }
    }

    public func label(language: AppLanguage) -> String {
        switch (self, language) {
        case (.sunny, .indonesian): return "Cerah"
        case (.sunny, .english): return "Sunny"
        case (.cloudy, .indonesian): return "Berawan"
        case (.cloudy, .english): return "Cloudy"
        case (.rainy, .indonesian): return "Hujan"
        case (.rainy, .english): return "Rainy"
        case (.snowy, .indonesian): return "Salju / Dingin"
        case (.snowy, .english): return "Snowy"
        case (.stormy, .indonesian): return "Badai Petir"
        case (.stormy, .english): return "Thunderstorm"
        }
    }
}

public struct WeatherSnapshot: Equatable, Sendable {
    public let cityName: String
    public let temperatureCelsius: Double
    public let weatherCode: Int
    public let isDay: Bool
    public let condition: WeatherConditionKind
    public let fetchedAt: Date

    public init(
        cityName: String,
        temperatureCelsius: Double,
        weatherCode: Int,
        isDay: Bool,
        condition: WeatherConditionKind,
        fetchedAt: Date = Date()
    ) {
        self.cityName = cityName
        self.temperatureCelsius = temperatureCelsius
        self.weatherCode = weatherCode
        self.isDay = isDay
        self.condition = condition
        self.fetchedAt = fetchedAt
    }

    public func bubblePayload(language: AppLanguage) -> SpeechBubblePayload {
        let tempText = String(format: "%.0f°C", temperatureCelsius)
        let tip: String
        switch (condition, language) {
        case (.sunny, .indonesian): tip = "Jangan lupa minum air & pakai kacamata hitam ya!"
        case (.sunny, .english): tip = "Bright and sunny — stay hydrated!"
        case (.rainy, .indonesian): tip = "Bawa payung kalau mau keluar ya, Meow!"
        case (.rainy, .english): tip = "Grab an umbrella if you head outside, Meow!"
        case (.stormy, .indonesian): tip = "Tetap aman di dalam ruangan ya!"
        case (.stormy, .english): tip = "Stay cozy and safe indoors!"
        case (.snowy, .indonesian): tip = "Dingin banget! Pakai jaket hangat ya~"
        case (.snowy, .english): tip = "Chilly out there! Bundle up warm~"
        case (.cloudy, .indonesian): tip = "Cuaca adem enak buat produktif~"
        case (.cloudy, .english): tip = "Mild weather — great time to focus~"
        }
        return SpeechBubblePayload(
            category: .weather,
            title: "\(condition.emoji) \(LocalizationProvider.text("notif.weather.title", language: language)) — \(cityName)",
            message: "\(tempText) • \(condition.label(language: language)). \(tip)",
            animationState: condition.catAnimationState,
            createdAt: fetchedAt,
            durationSeconds: 12.0,
            canSnooze: false
        )
    }
}

/// Privacy-first Open-Meteo API client (zero API keys) with pure JSON decoders & optional CoreLocation helper.
@MainActor
public final class WeatherService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published public private(set) var latestWeather: WeatherSnapshot?
    @Published public private(set) var isFetching: Bool = false
    @Published public private(set) var lastError: String?

    private var locationManager: CLLocationManager?
    private var locationCompletion: ((Double, Double) -> Void)?

    public override init() {
        super.init()
    }

    public func dispose() {
        locationManager?.stopUpdatingLocation()
        locationManager?.delegate = nil
        locationManager = nil
        locationCompletion = nil
    }

    public static func mapWMOCode(_ code: Int) -> WeatherConditionKind {
        switch code {
        case 0, 1:
            return .sunny
        case 2, 3, 45, 48:
            return .cloudy
        case 51...67, 80...82:
            return .rainy
        case 71...77, 85, 86:
            return .snowy
        case 95...99:
            return .stormy
        default:
            return .cloudy
        }
    }

    public static func decodeGeocodingResponse(_ data: Data) throws -> [WeatherCityResult] {
        struct Response: Decodable {
            let results: [WeatherCityResult]?
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        return decoded.results ?? []
    }

    public static func decodeForecastResponse(_ data: Data, cityName: String, now: Date = Date()) throws -> WeatherSnapshot {
        struct CurrentBlock: Decodable {
            let temperature_2m: Double
            let weather_code: Int
            let is_day: Int?
        }
        struct Response: Decodable {
            let current: CurrentBlock
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        let condition = mapWMOCode(decoded.current.weather_code)
        return WeatherSnapshot(
            cityName: cityName,
            temperatureCelsius: decoded.current.temperature_2m,
            weatherCode: decoded.current.weather_code,
            isDay: (decoded.current.is_day ?? 1) == 1,
            condition: condition,
            fetchedAt: now
        )
    }

    public func searchCities(query: String, language: AppLanguage = .indonesian) async throws -> [WeatherCityResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://geocoding-api.open-meteo.com/v1/search?name=\(encoded)&count=6&language=\(language.rawValue)&format=json") else {
            return []
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        return try WeatherService.decodeGeocodingResponse(data)
    }

    public func fetchCurrentWeather(latitude: Double, longitude: Double, cityName: String) async -> WeatherSnapshot? {
        isFetching = true
        lastError = nil
        defer { isFetching = false }

        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,weather_code,is_day&timezone=auto"
        guard let url = URL(string: urlStr) else { return nil }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let snapshot = try WeatherService.decodeForecastResponse(data, cityName: cityName)
            latestWeather = snapshot
            return snapshot
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    public func requestCurrentLocation(completion: @escaping (Double, Double) -> Void) {
        locationCompletion = completion
        if locationManager == nil {
            let manager = CLLocationManager()
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyKilometer
            locationManager = manager
        }
        locationManager?.requestWhenInUseAuthorization()
        locationManager?.requestLocation()
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coord = locations.first?.coordinate else { return }
        Task { @MainActor [weak self] in
            self?.locationCompletion?(coord.latitude, coord.longitude)
            self?.locationCompletion = nil
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.lastError = error.localizedDescription
            self?.locationCompletion = nil
        }
    }
}
