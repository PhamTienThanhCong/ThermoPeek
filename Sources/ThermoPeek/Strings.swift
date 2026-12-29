import Foundation
import ThermoPeekCore

enum LanguageChoice: String, CaseIterable {
    case system, english, vietnamese

    var strings: Strings {
        switch self {
        case .english: return .english
        case .vietnamese: return .vietnamese
        case .system:
            let vietnamese = Self.prefersVietnamese(
                languages: Locale.preferredLanguages, region: Locale.current.region?.identifier)
            return vietnamese ? .vietnamese : .english
        }
    }

    /// Many Macs in Vietnam run in English, so the region counts as well as the languages.
    static func prefersVietnamese(languages: [String], region: String?) -> Bool {
        region == "VN" || languages.contains { Locale.Language(identifier: $0).languageCode == .vietnamese }
    }
}

/// All visible text. A plain struct, so the compiler refuses a language with a missing sentence and
/// the language can change while the app runs.
struct Strings {
    struct Name {
        /// Everyday word.
        let title: String
        /// Technical short name, shown quietly beside it.
        var detail: String?
        /// Fits in the menu bar.
        let short: String
    }

    // Panel
    let cpuTemperature: String
    let levels: [HeatLevel: String]
    let advice: [HeatLevel: String]
    let slowedDown: String
    let reading: String
    let noTemperature: String
    let lastTenMinutes: String
    let hottestCore: String
    let noReading: String
    let names: [Metric: Name]
    let fanStopped: String
    let rpm: String
    let pin: String
    let unpin: String
    let pinLimit: String
    let pinHint: String

    // Menu bar and menus
    let openPanel: String
    let settings: String
    let quit: String
    let back: String

    // Settings
    let unit: String
    let launchAtLogin: String
    let launchNeedsApproval: String
    let launchFailed: String
    let needsBundle: String
    let alert: String
    let alertDenied: String
    let alertUnanswered: String
    let allow: String
    let openSystemSettings: String
    let language: String
    let systemLanguage: String

    // Notification
    let alertTitleFormat: String
    let alertBody: String

    /// For numbers: 1,850 in English, 1.850 in Vietnamese.
    let locale: Locale

    func name(_ metric: Metric) -> Name { names[metric] ?? Name(title: metric.rawValue, short: metric.rawValue) }
    func level(_ level: HeatLevel) -> String { levels[level] ?? "" }
    func alertTitle(_ temperature: String) -> String { String(format: alertTitleFormat, temperature) }

    /// The one sentence under the big number.
    func summary(level: HeatLevel, pressure: ThermalPressure) -> String {
        // Macs also slow down for other reasons, and "slowing down" beside "Cool" would only puzzle people.
        pressure >= .serious && level >= .hot ? slowedDown : advice[level] ?? ""
    }
}

extension Strings {
    static let english = Strings(
        cpuTemperature: "CPU temperature",
        levels: [.cool: "Cool", .warm: "Warm", .hot: "Hot", .critical: "Very hot"],
        advice: [
            .cool: "Everything is fine.",
            .warm: "Normal for a Mac at work.",
            .hot: "Your Mac is working hard, but still safe.",
            .critical: "Working flat out, but still safe.\nClose some apps to cool it down.",
        ],
        slowedDown: "Your Mac is slowing down to cool off.\nTry closing heavy apps.",
        reading: "Reading the sensors…",
        noTemperature: "ThermoPeek cannot read this Mac’s CPU temperature yet.",
        lastTenMinutes: "Last 10 minutes",
        hottestCore: "Hottest core",
        noReading: "no reading right now",
        names: [
            .cpu: Name(title: "CPU temperature", short: "CPU"),
            .gpu: Name(title: "Graphics", detail: "GPU", short: "GPU"),
            .ssd: Name(title: "Storage", detail: "SSD", short: "SSD"),
            .battery: Name(title: "Battery", short: "BAT"),
            .fan: Name(title: "Fan", short: "FAN"),
            .cpuLoad: Name(title: "CPU load", short: "CPU"),
            .memory: Name(title: "Memory used", detail: "RAM", short: "RAM"),
        ],
        fanStopped: "Off",
        rpm: "rpm",
        pin: "Show in menu bar",
        unpin: "Remove from menu bar",
        pinLimit: "Up to 3 readings",
        pinHint: "Pin a value to see it in the menu bar.",
        openPanel: "Click for details",
        settings: "Settings",
        quit: "Quit",
        back: "Back",
        unit: "Temperature unit",
        launchAtLogin: "Open at login",
        launchNeedsApproval: "Waiting for your approval in System Settings, under Login Items.",
        launchFailed: "macOS did not accept the change. Please try again.",
        needsBundle: "Only works in the installed app.",
        alert: "Notify me when the CPU is very hot",
        alertDenied: "macOS is blocking notifications from ThermoPeek.",
        alertUnanswered: "ThermoPeek does not have permission to notify you yet.",
        allow: "Allow notifications",
        openSystemSettings: "Open System Settings",
        language: "Language",
        systemLanguage: "System",
        alertTitleFormat: "CPU is very hot: %@",
        alertBody: "Closing heavy apps will help it cool down.",
        locale: Locale(identifier: "en_US")
    )

    static let vietnamese = Strings(
        cpuTemperature: "Nhiệt độ CPU",
        levels: [.cool: "Mát", .warm: "Ấm", .hot: "Nóng", .critical: "Rất nóng"],
        advice: [
            .cool: "Mọi thứ đều ổn.",
            .warm: "Bình thường khi máy đang làm việc.",
            .hot: "Máy đang làm việc nặng, vẫn an toàn.",
            .critical: "Máy đang chạy hết sức, vẫn an toàn.\nTắt bớt ứng dụng nếu muốn mát hơn.",
        ],
        slowedDown: "Máy đang chạy chậm lại để hạ nhiệt.\nNên tắt bớt ứng dụng nặng.",
        reading: "Đang đọc cảm biến…",
        noTemperature: "ThermoPeek chưa đọc được nhiệt độ CPU của máy này.",
        lastTenMinutes: "10 phút qua",
        hottestCore: "Nhân nóng nhất",
        noReading: "chưa có số liệu",
        names: [
            .cpu: Name(title: "Nhiệt độ CPU", short: "CPU"),
            .gpu: Name(title: "Đồ họa", detail: "GPU", short: "GPU"),
            .ssd: Name(title: "Ổ cứng", detail: "SSD", short: "SSD"),
            .battery: Name(title: "Pin", short: "PIN"),
            .fan: Name(title: "Quạt", short: "QUẠT"),
            .cpuLoad: Name(title: "Mức tải CPU", short: "CPU"),
            .memory: Name(title: "Bộ nhớ đã dùng", detail: "RAM", short: "RAM"),
        ],
        fanStopped: "Đang tắt",
        rpm: "vòng/phút",
        pin: "Hiện trên thanh menu",
        unpin: "Bỏ khỏi thanh menu",
        pinLimit: "Tối đa 3 chỉ số",
        pinHint: "Bấm ghim để hiện chỉ số trên thanh menu.",
        openPanel: "Bấm để xem chi tiết",
        settings: "Cài đặt",
        quit: "Thoát",
        back: "Quay lại",
        unit: "Đơn vị nhiệt độ",
        launchAtLogin: "Tự mở khi bật máy",
        launchNeedsApproval: "Cần bạn cho phép trong phần Mục đăng nhập của Cài đặt hệ thống.",
        launchFailed: "macOS chưa chấp nhận thay đổi này. Bạn thử lại nhé.",
        needsBundle: "Chỉ dùng được khi đã cài ứng dụng.",
        alert: "Báo khi CPU rất nóng",
        alertDenied: "macOS đang chặn thông báo của ThermoPeek.",
        alertUnanswered: "ThermoPeek chưa được phép gửi thông báo.",
        allow: "Cho phép thông báo",
        openSystemSettings: "Mở Cài đặt hệ thống",
        language: "Ngôn ngữ",
        systemLanguage: "Theo hệ thống",
        alertTitleFormat: "CPU đang rất nóng: %@",
        alertBody: "Tắt bớt ứng dụng nặng sẽ giúp máy nguội nhanh hơn.",
        locale: Locale(identifier: "vi_VN")
    )
}
