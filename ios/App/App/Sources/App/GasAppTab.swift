import SwiftUI
import UIKit

enum GasAppTab: String, CaseIterable, Identifiable, Hashable {
    case gasPoints
    case moneyCount
    case locations
    case clipboard
    case utilities

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gasPoints: return "Điểm gas"
        case .moneyCount: return "Đếm tiền"
        case .locations: return "Vị trí"
        case .clipboard: return "Clipboard"
        case .utilities: return "Tiện ích"
        }
    }

    var symbolName: String {
        switch self {
        case .gasPoints: return "flame.fill"
        case .moneyCount: return "banknote.fill"
        case .locations: return "mappin.and.ellipse"
        case .clipboard: return "doc.on.clipboard.fill"
        case .utilities: return "square.grid.2x2.fill"
        }
    }

    var webPage: GasWebPage? {
        switch self {
        case .gasPoints: return .gasPoints
        case .moneyCount: return .moneyCount
        case .locations: return .locations
        case .clipboard: return .clipboard
        case .utilities: return nil
        }
    }
}

enum GasWebPage: String, CaseIterable, Identifiable, Hashable {
    case gasPoints = "index.html"
    case moneyCount = "diemtien.html"
    case locations = "vitri.html"
    case clipboard = "clipboard.html"
    case salary = "tinhluong.html"
    case gasRemaining = "tinhgascon.html"
    case prediction = "dudoandiemgas.html"

    var id: String { rawValue }

    var fileName: String { rawValue }

    var title: String {
        switch self {
        case .gasPoints: return "Điểm gas"
        case .moneyCount: return "Đếm tiền"
        case .locations: return "Vị trí"
        case .clipboard: return "Clipboard"
        case .salary: return "Công & lương"
        case .gasRemaining: return "Gas còn lại"
        case .prediction: return "Dự đoán"
        }
    }

    var navigationTitle: String {
        switch self {
        case .gasPoints: return "Quản lý điểm gas"
        case .moneyCount: return "Đếm tiền theo mệnh giá"
        case .locations: return "Vị trí điểm gas"
        case .clipboard: return "Lưu Clipboard"
        case .salary: return "Tính công & lương"
        case .gasRemaining: return "Tính tiền gas còn lại"
        case .prediction: return "Dự đoán điểm gas"
        }
    }

    var symbolName: String {
        switch self {
        case .gasPoints: return "flame.fill"
        case .moneyCount: return "banknote.fill"
        case .locations: return "mappin.and.ellipse"
        case .clipboard: return "doc.on.clipboard.fill"
        case .salary: return "calendar.badge.clock"
        case .gasRemaining: return "gauge.with.dots.needle.33percent"
        case .prediction: return "bolt.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .gasPoints: return "Theo dõi điểm gas, chi tiêu và đồng bộ theo ca"
        case .moneyCount: return "Đếm mệnh giá và đối soát tiền nộp cuối ca"
        case .locations: return "Tra cứu tọa độ GPS và địa chỉ giao gas"
        case .clipboard: return "Lịch sử sao chép và ghép báo cáo ca"
        case .salary: return "Thống kê ngày công, tăng ca và lương tháng"
        case .gasRemaining: return "Quy đổi tiền gas còn lại theo số lượng bình"
        case .prediction: return "Phân tích chu kỳ giao gas và điểm sắp hết"
        }
    }

    var primaryActionTitle: String {
        switch self {
        case .gasPoints: return "Thêm"
        case .moneyCount: return "Lưu"
        case .locations: return "Tải lại"
        case .clipboard: return "Ghép"
        case .salary: return "Sao chép"
        case .gasRemaining: return "Tính"
        case .prediction: return "Báo cáo"
        }
    }

    var owningTab: GasAppTab {
        switch self {
        case .gasPoints: return .gasPoints
        case .moneyCount: return .moneyCount
        case .locations: return .locations
        case .clipboard: return .clipboard
        case .salary, .gasRemaining, .prediction: return .utilities
        }
    }

    static func from(fileName: String) -> GasWebPage? {
        let lower = fileName.lowercased()
        return Self.allCases.first { $0.fileName.lowercased() == lower }
    }
}

enum AppColorSchemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Theo hệ thống"
        case .light: return "Chế độ sáng"
        case .dark: return "Chế độ tối"
        }
    }

    var symbolName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var uiStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }

    var jsThemeValue: String? {
        switch self {
        case .system: return nil
        case .light: return "light"
        case .dark: return "dark"
        }
    }
}

struct LiveShiftSummary: Equatable {
    var shiftName: String
    var count: Int
    var totalFormatted: String
    var daNop: Int
    var chuaNop: Int
    var expenseFormatted: String
    var updatedAt: String

    static let empty = LiveShiftSummary(
        shiftName: "Ca hiện tại",
        count: 0,
        totalFormatted: "0 đ",
        daNop: 0,
        chuaNop: 0,
        expenseFormatted: "0 đ",
        updatedAt: "Chưa đồng bộ"
    )

    static func loadFromSharedDefaults() -> LiveShiftSummary {
        let suite = UserDefaults(suiteName: "group.com.vnpost.gasmanager.v2")
        let std = UserDefaults.standard
        let source: UserDefaults = (suite?.string(forKey: "widget_shift") != nil) ? (suite ?? std) : std

        let shift = source.string(forKey: "widget_shift") ?? "Ca hiện tại"
        let count = source.integer(forKey: "widget_count")
        let totalFormatted = source.string(forKey: "widget_totalFormatted") ?? "0 đ"
        let daNop = source.integer(forKey: "widget_daNop")
        let chuaNop = source.integer(forKey: "widget_chuaNop")
        let expenseFormatted = source.string(forKey: "widget_expenseFormatted") ?? "0 đ"
        let updatedAt = source.string(forKey: "widget_updatedAt") ?? "Chưa đồng bộ"

        return LiveShiftSummary(
            shiftName: shift,
            count: count,
            totalFormatted: totalFormatted,
            daNop: daNop,
            chuaNop: chuaNop,
            expenseFormatted: expenseFormatted,
            updatedAt: updatedAt
        )
    }
}
