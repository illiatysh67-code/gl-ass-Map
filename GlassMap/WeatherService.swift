import Foundation

struct WeatherInfo {
    let temperature: Double
    let symbol: String
}

struct DailyForecast: Identifiable {
    let id = UUID()
    let date: Date
    let maxTemp: Double
    let minTemp: Double
    let symbol: String
}

struct WeatherReport {
    let current: WeatherInfo
    let days: [DailyForecast]
}

/// Current conditions and 7-day forecast from Open-Meteo (free, no API key).
enum WeatherService {
    private struct Response: Decodable {
        struct Current: Decodable {
            let temperature: Double
            let weathercode: Int
        }
        struct Daily: Decodable {
            let time: [String]
            let weathercode: [Int]
            let temperature_2m_max: [Double]
            let temperature_2m_min: [Double]
        }
        let current_weather: Current
        let daily: Daily
    }

    static func fetch(latitude: Double, longitude: Double) async throws -> WeatherReport {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "current_weather", value: "true"),
            URLQueryItem(name: "daily", value: "weathercode,temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_days", value: "7"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let decoded = try JSONDecoder().decode(Response.self, from: data)

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"

        let daily = decoded.daily
        let days = daily.time.indices.map { i in
            DailyForecast(
                date: formatter.date(from: daily.time[i]) ?? Date(),
                maxTemp: daily.temperature_2m_max[i],
                minTemp: daily.temperature_2m_min[i],
                symbol: symbol(for: daily.weathercode[i]))
        }

        let current = decoded.current_weather
        return WeatherReport(
            current: WeatherInfo(temperature: current.temperature, symbol: symbol(for: current.weathercode)),
            days: days)
    }

    static func symbol(for code: Int) -> String {
        switch code {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }
}
