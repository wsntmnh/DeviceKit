// TemperatureEstimator.swift — CPU / device temperature ESTIMATE.
//
// iOS does not expose any hardware temperature sensor to third-party apps,
// so there is no true temperature reading. This estimator follows the same
// approach Device Kit documents: a 32 °C baseline adjusted by CPU load,
// charging state, screen brightness and uptime. The result is always
// labelled 估算 in the UI and must never be presented as a sensor reading.
import Foundation

enum TemperatureEstimator {
    /// Estimated device temperature in °C.
    /// - cpuLoad: 0.0-1.0 (total CPU usage fraction).
    /// - isCharging: true while the charger is connected.
    /// - brightness: 0.0-1.0 screen brightness.
    /// - uptimeHours: hours since boot.
    /// - thermalState: ProcessInfo thermal state.
    static func estimate(
        cpuLoad: Double,
        isCharging: Bool,
        brightness: Double,
        uptimeHours: Double,
        thermalState: ProcessInfo.ThermalState
    ) -> Double {
        var temp = 32.0
        temp += cpuLoad * 8.0
        if isCharging { temp += 2.0 }
        temp += brightness * 2.0
        temp += min(uptimeHours, 4.0) * 0.5
        if thermalState == .fair { temp += 1.0 }
        if thermalState == .serious { temp += 4.0 }
        if thermalState == .critical { temp += 8.0 }
        return min(max(temp, 30.0), 48.0)
    }

    /// Thermal warning level (6 levels, like Device Kit's display).
    static func level(for temperature: Double) -> Int {
        if temperature < 34 { return 1 }
        if temperature < 36 { return 2 }
        if temperature < 38 { return 3 }
        if temperature < 40 { return 4 }
        if temperature < 42 { return 5 }
        return 6
    }

    /// Short Chinese label for a level.
    static func levelLabel(for temperature: Double) -> String {
        if temperature < 34 { return "凉爽" }
        if temperature < 36 { return "正常" }
        if temperature < 38 { return "微热" }
        if temperature < 40 { return "偏热" }
        if temperature < 42 { return "较热" }
        return "过热"
    }

    /// The disclaimer shown next to every temperature value in the UI.
    static let disclaimer = "估算值：iOS 不向第三方 App 开放硬件温度传感器，本温度以 32℃ 为基准，结合 CPU 负载、充电状态、屏幕亮度和运行时长推算，仅供参考。"
}
