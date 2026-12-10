// ChargingEstimator.swift — charging power ESTIMATE.
//
// iOS has no public API for charging wattage. This estimator watches the
// battery-level slope while charging and converts it with the device's
// nominal battery energy (Wh): watts = level-rise-per-hour x capacity.
// The result is always labelled 估算. Level is reported in whole percent,
// so a stable estimate needs a few minutes of charging data.
import Foundation

struct ChargingEstimate {
    /// Estimated charging power in watts.
    var watts: Double
    /// Tier label: 慢充 / 普通 / 快充 / 超快充.
    var tier: String
}

final class ChargingEstimator {
    private var samples: [(date: Date, level: Float)] = []
    /// Minimum span before an estimate is produced (60 s).
    private let minSpan: TimeInterval = 60

    /// Record one battery reading. Returns an estimate once enough charging
    /// data exists, otherwise nil (UI shows "估算中…").
    func record(level: Float, isCharging: Bool, date: Date = Date()) -> ChargingEstimate? {
        guard isCharging else {
            samples.removeAll()
            return nil
        }
        samples.append((date, level))
        // Keep only the last 10 minutes of samples.
        samples.removeAll { date.timeIntervalSince($0.date) > 600 }
        guard samples.count >= 2 else { return nil }
        guard let first = samples.first, let last = samples.last else { return nil }
        let span = last.date.timeIntervalSince(first.date)
        guard span >= minSpan else { return nil }
        let delta = Double(last.level - first.level)
        guard delta > 0 else { return nil }
        let hours = span / 3600.0
        let watts = (delta / hours) * Self.capacityWh
        return ChargingEstimate(watts: watts, tier: Self.tier(for: watts))
    }

    /// Nominal battery energy (Wh) for the current model. Unknown models
    /// fall back to 15 Wh; the value only scales the estimate.
    static var capacityWh: Double {
        capacityTable[DeviceInfo.modelIdentifier] ?? 15.0
    }

    static func tier(for watts: Double) -> String {
        if watts < 7.5 { return "慢充" }
        if watts < 15 { return "普通" }
        if watts < 27 { return "快充" }
        return "超快充"
    }

    private static let capacityTable: [String: Double] = [
        "iPhone17,1": 14.0, "iPhone17,2": 17.8,
        "iPhone17,3": 13.5, "iPhone17,4": 17.3, "iPhone17,5": 14.9,
        "iPhone16,1": 12.7, "iPhone16,2": 17.0,
        "iPhone15,2": 12.7, "iPhone15,3": 17.0,
        "iPhone15,4": 12.7, "iPhone15,5": 16.6,
        "iPhone14,2": 12.4, "iPhone14,3": 16.9,
        "iPhone14,4": 9.3, "iPhone14,5": 12.7,
        "iPhone13,1": 9.3, "iPhone13,2": 12.4,
        "iPhone13,3": 12.0, "iPhone13,4": 16.8,
        "iPhone12,1": 11.9, "iPhone12,3": 11.7,
        "iPhone12,5": 14.2, "iPhone12,8": 6.9,
        "iPhone11,2": 10.1, "iPhone11,4": 12.4,
        "iPhone11,6": 12.4, "iPhone11,8": 11.4
    ]
}
