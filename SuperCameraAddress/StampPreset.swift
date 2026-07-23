import SwiftUI
import CoreLocation

/// 用途別プリセット。焼き込む項目とアクセントカラー、見出しを切り替える。
enum StampPreset: String, CaseIterable, Identifiable {
    case accident
    case realestate
    case security
    case tourism

    var id: String { rawValue }

    var titleJa: String {
        switch self {
        case .accident: return "現場記録"
        case .realestate: return "物件記録"
        case .security: return "証拠写真"
        case .tourism: return "旅ログ"
        }
    }

    var titleEn: String {
        switch self {
        case .accident: return "SITE RECORD"
        case .realestate: return "PROPERTY"
        case .security: return "EVIDENCE"
        case .tourism: return "TRAVEL LOG"
        }
    }

    var menuLabel: String {
        switch self {
        case .accident: return "事故・現場"
        case .realestate: return "不動産"
        case .security: return "防犯・証拠"
        case .tourism: return "観光・旅"
        }
    }

    var icon: String {
        switch self {
        case .accident: return "exclamationmark.triangle.fill"
        case .realestate: return "house.fill"
        case .security: return "lock.shield.fill"
        case .tourism: return "airplane"
        }
    }

    /// アクセントカラー（hex）
    var accentHex: String {
        switch self {
        case .accident: return "5EEAD4"
        case .realestate: return "93C5FD"
        case .security: return "FCA5A5"
        case .tourism: return "FDE68A"
        }
    }

    var accentColor: Color { Color(hex: accentHex) }
    var accentUIColor: UIColor { UIColor(hex: accentHex) }

    // 焼き込み項目の切り替え
    var showLandmark: Bool {
        switch self {
        case .accident, .realestate, .tourism: return true
        case .security: return false
        }
    }

    var showWeather: Bool {
        switch self {
        case .accident, .tourism: return true
        case .realestate, .security: return false
        }
    }

    var showAltitudeHeading: Bool {
        switch self {
        case .accident, .security: return true
        case .realestate, .tourism: return false
        }
    }

    /// 座標を秒まで精密表示するか（防犯・証拠用途）
    var preciseCoordinate: Bool { self == .security }

    /// 秒まで時刻を表示するか
    var showSeconds: Bool { self == .security }

    /// 改ざん防止ハッシュを表示するか
    var showHash: Bool { self == .security }
}

/// 撮影時に確定させるメタデータのスナップショット。
struct CaptureMetadata {
    var address: String
    var postalCode: String
    var landmark: String
    var coordinate: CLLocationCoordinate2D?
    var altitude: Double?
    var headingTextJa: String
    var headingDegrees: Double?
    var weather: String
    var date: Date
    var preset: StampPreset

    /// "N35.6812 E139.7671" 形式（精密時は小数6桁、通常4桁）
    func coordinateText(precise: Bool) -> String {
        guard let c = coordinate else { return "" }
        let digits = precise ? 6 : 4
        let latDir = c.latitude >= 0 ? "N" : "S"
        let lonDir = c.longitude >= 0 ? "E" : "W"
        let lat = String(format: "%.\(digits)f", abs(c.latitude))
        let lon = String(format: "%.\(digits)f", abs(c.longitude))
        return "\(latDir)\(lat) \(lonDir)\(lon)"
    }

    func dateText() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = preset.showSeconds ? "yyyy-MM-dd HH:mm:ss" : "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }
}
