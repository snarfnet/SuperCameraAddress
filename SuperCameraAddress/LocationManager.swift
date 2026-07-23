import CoreLocation
import Combine
import Foundation

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()

    @Published var address: String = ""
    @Published var landmark: String = ""
    @Published var postalCode: String = ""
    @Published var coordinate: CLLocationCoordinate2D?
    @Published var altitude: Double?
    @Published var headingDegrees: Double?
    @Published var headingTextJa: String = ""
    @Published var weather: String = ""

    private var lastGeocodedLocation: CLLocation?
    private var lastWeatherLocation: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        coordinate = location.coordinate
        if location.verticalAccuracy >= 0 {
            altitude = location.altitude
        }

        if let last = lastGeocodedLocation, location.distance(from: last) < 10 {
            return
        }
        lastGeocodedLocation = location

        geocoder.cancelGeocode()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            guard let self, let pm = placemarks?.first else { return }
            self.buildAddress(from: pm)
            self.fetchNearbyLandmark(lat: location.coordinate.latitude, lon: location.coordinate.longitude)
        }

        if lastWeatherLocation == nil || location.distance(from: lastWeatherLocation!) > 3000 {
            lastWeatherLocation = location
            fetchWeather(lat: location.coordinate.latitude, lon: location.coordinate.longitude)
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let degrees = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        guard degrees >= 0 else { return }
        headingDegrees = degrees
        headingTextJa = LocationManager.compass16Ja(degrees)
    }

    private func buildAddress(from pm: CLPlacemark) {
        var parts: [String] = []
        if let admin = pm.administrativeArea { parts.append(admin) }
        if let locality = pm.locality { parts.append(locality) }
        if let subLocality = pm.subLocality { parts.append(subLocality) }
        if let thoroughfare = pm.thoroughfare { parts.append(thoroughfare) }
        if let subThoroughfare = pm.subThoroughfare { parts.append(subThoroughfare) }
        address = parts.joined()
        postalCode = pm.postalCode ?? ""
    }

    // MARK: - 16方位

    static func compass16Ja(_ degrees: Double) -> String {
        let dirs = ["北", "北北東", "北東", "東北東", "東", "東南東", "南東", "南南東",
                    "南", "南南西", "南西", "西南西", "西", "西北西", "北西", "北北西"]
        let idx = Int((degrees + 11.25) / 22.5) % 16
        return dirs[idx]
    }

    // MARK: - 天候（Open-Meteo）

    private func fetchWeather(lat: Double, lon: Double) {
        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code"
        guard let url = URL(string: urlStr) else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8

        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            guard let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let current = json["current"] as? [String: Any] else {
                return
            }
            let temp = current["temperature_2m"] as? Double
            let code = current["weather_code"] as? Int ?? -1
            let emoji = LocationManager.weatherEmoji(code)

            DispatchQueue.main.async {
                if let temp {
                    self?.weather = "\(emoji) \(Int(temp.rounded()))℃"
                } else {
                    self?.weather = emoji
                }
            }
        }.resume()
    }

    static func weatherEmoji(_ code: Int) -> String {
        switch code {
        case 0: return "☀️"
        case 1, 2, 3: return "⛅"
        case 45, 48: return "🌫️"
        case 51...67: return "🌧️"
        case 71...77: return "❄️"
        case 80...82: return "🌦️"
        case 85, 86: return "🌨️"
        case 95...99: return "⛈️"
        default: return "☁️"
        }
    }

    // MARK: - 最寄り施設（Overpass）

    func fetchNearbyLandmark(lat: Double, lon: Double) {
        let query = """
        [out:json][timeout:5];
        (
          node["railway"="station"](around:500,\(lat),\(lon));
          way["railway"="station"](around:500,\(lat),\(lon));
          node["leisure"="park"](around:200,\(lat),\(lon));
          way["leisure"="park"](around:200,\(lat),\(lon));
          relation["leisure"="park"](around:200,\(lat),\(lon));
          node["amenity"~"hospital|school|police|fire_station"](around:300,\(lat),\(lon));
          way["amenity"~"hospital|school|police|fire_station"](around:300,\(lat),\(lon));
          node["tourism"~"museum|temple|shrine"](around:300,\(lat),\(lon));
          way["tourism"~"museum|temple|shrine"](around:300,\(lat),\(lon));
          node["historic"](around:300,\(lat),\(lon));
        );
        out center 5;
        """

        guard let url = URL(string: "https://overpass-api.de/api/interpreter") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = "data=\(query)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)?.data(using: .utf8)
        request.timeoutInterval = 8

        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            guard let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let elements = json["elements"] as? [[String: Any]] else {
                return
            }

            var best: (name: String, dist: Double, type: String)?
            for el in elements {
                guard let tags = el["tags"] as? [String: String],
                      let name = tags["name"] ?? tags["name:ja"] else { continue }

                let elLat: Double
                let elLon: Double
                if let center = el["center"] as? [String: Double] {
                    elLat = center["lat"] ?? 0
                    elLon = center["lon"] ?? 0
                } else {
                    elLat = el["lat"] as? Double ?? 0
                    elLon = el["lon"] as? Double ?? 0
                }

                let dist = self?.distance(lat1: lat, lon1: lon, lat2: elLat, lon2: elLon) ?? 9999

                let type: String
                if tags["railway"] == "station" { type = "station" }
                else if tags["leisure"] == "park" { type = "park" }
                else { type = "facility" }

                if best == nil || dist < best!.dist {
                    best = (name, dist, type)
                }
            }

            DispatchQueue.main.async {
                if let best {
                    let suffix: String
                    switch best.type {
                    case "station":
                        let distM = Int(best.dist)
                        suffix = distM < 100 ? "\(best.name)駅の近く" : "\(best.name)駅まで約\(distM)m"
                    case "park":
                        suffix = "\(best.name)"
                    default:
                        suffix = "\(best.name) 付近"
                    }
                    self?.landmark = suffix
                } else {
                    self?.landmark = ""
                }
            }
        }.resume()
    }

    private func distance(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let loc1 = CLLocation(latitude: lat1, longitude: lon1)
        let loc2 = CLLocation(latitude: lat2, longitude: lon2)
        return loc1.distance(from: loc2)
    }

    /// 現在の状態から撮影メタデータを確定させる。
    func snapshot(preset: StampPreset) -> CaptureMetadata {
        CaptureMetadata(
            address: address,
            postalCode: postalCode,
            landmark: landmark,
            coordinate: coordinate,
            altitude: altitude,
            headingTextJa: headingTextJa,
            headingDegrees: headingDegrees,
            weather: weather,
            date: Date(),
            preset: preset
        )
    }
}
