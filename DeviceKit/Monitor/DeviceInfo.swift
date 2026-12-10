// DeviceInfo.swift — device identity from sysctl + UIKit.
// Model / chip / screen / RAM lookups cover recent iPhones (including
// iPhone17,2 = iPhone 16 Pro Max); unknown identifiers fall back to the raw
// hw.machine string instead of inventing a name.
import Foundation
import UIKit

enum DeviceInfo {
    /// Raw hardware identifier, e.g. "iPhone17,2".
    static var modelIdentifier: String {
        var size = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        var machine = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.machine", &machine, &size, nil, 0)
        return String(cString: machine)
    }

    /// Marketing name, e.g. "iPhone 16 Pro Max".
    static var modelName: String {
        modelNames[modelIdentifier] ?? modelIdentifier
    }

    /// Chip name, e.g. "A18 Pro". Empty lookup -> "—".
    static var chipName: String {
        chipNames[modelIdentifier] ?? "—"
    }

    /// Total physical memory in bytes (hw.memsize).
    static var totalMemory: UInt64 {
        var size: UInt64 = 0
        var sizeLen = MemoryLayout<UInt64>.size
        sysctlbyname("hw.memsize", &size, &sizeLen, nil, 0)
        return size
    }

    /// iOS version string, e.g. "27.2".
    static var systemVersion: String {
        UIDevice.current.systemVersion
    }

    /// Screen native resolution, e.g. "1320 × 2868".
    static var screenResolution: String {
        let bounds = UIScreen.main.nativeBounds
        return String(format: "%.0f × %.0f", bounds.width, bounds.height)
    }

    /// Screen scale factor (3.0 on Pro iPhones).
    static var screenScale: CGFloat {
        UIScreen.main.scale
    }

    /// Pixels per inch from the model table. "—" when unknown.
    static var screenPPI: String {
        if let ppi = ppiTable[modelIdentifier] { return "\(ppi)" }
        return "—"
    }

    /// System uptime in seconds.
    static var uptime: TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    // MARK: - Lookup tables (recent iPhones; extend as new models ship)

    private static let modelNames: [String: String] = [
        "iPhone17,1": "iPhone 16 Pro",
        "iPhone17,2": "iPhone 16 Pro Max",
        "iPhone17,3": "iPhone 16",
        "iPhone17,4": "iPhone 16 Plus",
        "iPhone17,5": "iPhone 16e",
        "iPhone16,1": "iPhone 15 Pro",
        "iPhone16,2": "iPhone 15 Pro Max",
        "iPhone15,2": "iPhone 14 Pro",
        "iPhone15,3": "iPhone 14 Pro Max",
        "iPhone15,4": "iPhone 14",
        "iPhone15,5": "iPhone 14 Plus",
        "iPhone14,2": "iPhone 13 Pro",
        "iPhone14,3": "iPhone 13 Pro Max",
        "iPhone14,4": "iPhone 13 mini",
        "iPhone14,5": "iPhone 13",
        "iPhone13,1": "iPhone 12 mini",
        "iPhone13,2": "iPhone 12",
        "iPhone13,3": "iPhone 12 Pro",
        "iPhone13,4": "iPhone 12 Pro Max",
        "iPhone12,1": "iPhone 11",
        "iPhone12,3": "iPhone 11 Pro",
        "iPhone12,5": "iPhone 11 Pro Max",
        "iPhone12,8": "iPhone SE (第 2 代)",
        "iPhone11,2": "iPhone XS",
        "iPhone11,4": "iPhone XS Max",
        "iPhone11,6": "iPhone XS Max",
        "iPhone11,8": "iPhone XR",
        "iPhone10,3": "iPhone X",
        "iPhone10,6": "iPhone X",
        "iPhone10,1": "iPhone 8",
        "iPhone10,4": "iPhone 8",
        "iPhone10,2": "iPhone 8 Plus",
        "iPhone10,5": "iPhone 8 Plus",
        "iPhone9,1": "iPhone 7",
        "iPhone9,3": "iPhone 7",
        "iPhone9,2": "iPhone 7 Plus",
        "iPhone9,4": "iPhone 7 Plus",
        "iPad14,1": "iPad mini (第 6 代)",
        "iPad14,2": "iPad mini (第 6 代)",
        "iPad13,1": "iPad Air (第 4 代)",
        "iPad13,2": "iPad Air (第 4 代)",
        "iPad13,16": "iPad Air (第 5 代)",
        "iPad13,17": "iPad Air (第 5 代)",
        "iPad13,4": "iPad Pro 11 英寸 (第 3 代)",
        "iPad13,8": "iPad Pro 12.9 英寸 (第 5 代)",
        "iPad14,3": "iPad Pro 11 英寸 (第 4 代)",
        "iPad14,5": "iPad Pro 12.9 英寸 (第 6 代)",
        "iPad16,3": "iPad Pro 11 英寸 (M4)",
        "iPad16,5": "iPad Pro 13 英寸 (M4)"
    ]

    private static let chipNames: [String: String] = [
        "iPhone17,1": "A18 Pro", "iPhone17,2": "A18 Pro",
        "iPhone17,3": "A18", "iPhone17,4": "A18", "iPhone17,5": "A18",
        "iPhone16,1": "A17 Pro", "iPhone16,2": "A17 Pro",
        "iPhone15,2": "A16 Bionic", "iPhone15,3": "A16 Bionic",
        "iPhone15,4": "A16 Bionic", "iPhone15,5": "A16 Bionic",
        "iPhone14,2": "A15 Bionic", "iPhone14,3": "A15 Bionic",
        "iPhone14,4": "A15 Bionic", "iPhone14,5": "A15 Bionic",
        "iPhone13,1": "A14 Bionic", "iPhone13,2": "A14 Bionic",
        "iPhone13,3": "A14 Bionic", "iPhone13,4": "A14 Bionic",
        "iPhone12,1": "A13 Bionic", "iPhone12,3": "A13 Bionic",
        "iPhone12,5": "A13 Bionic", "iPhone12,8": "A13 Bionic",
        "iPhone11,2": "A12 Bionic", "iPhone11,4": "A12 Bionic",
        "iPhone11,6": "A12 Bionic", "iPhone11,8": "A12 Bionic",
        "iPhone10,3": "A11 Bionic", "iPhone10,6": "A11 Bionic",
        "iPhone10,1": "A11 Bionic", "iPhone10,4": "A11 Bionic",
        "iPhone10,2": "A11 Bionic", "iPhone10,5": "A11 Bionic",
        "iPad14,1": "A15 Bionic", "iPad14,2": "A15 Bionic",
        "iPad13,1": "A14 Bionic", "iPad13,2": "A14 Bionic",
        "iPad13,16": "M1", "iPad13,17": "M1",
        "iPad13,4": "M1", "iPad13,8": "M1",
        "iPad14,3": "M2", "iPad14,5": "M2",
        "iPad16,3": "M4", "iPad16,5": "M4"
    ]

    private static let ppiTable: [String: Int] = [
        "iPhone17,1": 460, "iPhone17,2": 460, "iPhone17,3": 460, "iPhone17,4": 460,
        "iPhone17,5": 460,
        "iPhone16,1": 460, "iPhone16,2": 460,
        "iPhone15,2": 460, "iPhone15,3": 460, "iPhone15,4": 460, "iPhone15,5": 460,
        "iPhone14,2": 460, "iPhone14,3": 460, "iPhone14,4": 476, "iPhone14,5": 460,
        "iPhone13,1": 476, "iPhone13,2": 460, "iPhone13,3": 460, "iPhone13,4": 458,
        "iPhone12,1": 326, "iPhone12,3": 458, "iPhone12,5": 458, "iPhone12,8": 326,
        "iPhone11,2": 458, "iPhone11,4": 458, "iPhone11,6": 458, "iPhone11,8": 326,
        "iPhone10,3": 458, "iPhone10,6": 458,
        "iPhone10,1": 326, "iPhone10,4": 326, "iPhone10,2": 401, "iPhone10,5": 401
    ]
}
