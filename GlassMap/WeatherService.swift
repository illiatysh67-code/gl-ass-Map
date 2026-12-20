import Foundation

struct WeatherInfo {
    let temperature: Double
    let symbol: String
}

/// Current weather from Open-Meteo (free, no API key needed).
enum WeatherService {
    private struct Response: Decodable {
        struct Current: Decodable {
            let temperature: Double
            let weathercode: Int
        }
        let current_weather: Current
    }

    static func fetch(latitude: Double, longitude: Double) async throws -> WeatherInfo {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "current_weather", value: "true")
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        let current = decoded.current_weather
        return WeatherInfo(temperature: current.temperature,
                           symbol: symbol(for: current.weathercode))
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
