// LiveActivityAttributes.swift — ActivityKit attributes shared by the app
// and the widget extension. This file is compiled into BOTH targets (it is
// listed in the app target's Sources phase and in the widget target's), so
// the app can start the activity and the extension can render it.
import ActivityKit
import Foundation

struct DeviceActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// CPU usage fraction 0.0-1.0.
        var cpuUsage: Double
        /// Estimated device temperature in °C.
        var temperature: Double
        /// Download speed in bytes/second.
        var downloadSpeed: Double
        /// Upload speed in bytes/second.
        var uploadSpeed: Double
        /// Battery level 0.0-1.0 (-1 when unknown).
        var batteryLevel: Double
    }

    var deviceName: String
}
