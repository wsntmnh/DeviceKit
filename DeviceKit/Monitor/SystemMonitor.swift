// SystemMonitor.swift — live system stats from public / mach APIs.
// CPU via host_statistics (HOST_CPU_LOAD_INFO), memory via
// host_statistics64 (HOST_VM_INFO64), storage via FileManager, battery via
// UIDevice, network speed via getifaddrs byte counters on en0 (Wi-Fi) and
// pdp_ip0 (cellular). No private APIs, no third-party code.
//
// SystemStatsReader is a plain stateful reader (previous counters for
// deltas). SystemMonitor wraps it in an ObservableObject ticking once per
// second and keeps the last 60 samples for the history charts. The widget
// extension reuses the same reader with a static instance.
import Foundation
import UIKit
import Combine

// MARK: - Snapshot

struct SystemSnapshot {
    var date: Date = Date()
    // CPU fractions 0.0-1.0 (user / system / idle of the last interval).
    var cpuUser: Double = 0
    var cpuSystem: Double = 0
    var cpuIdle: Double = 1
    var cpuTotal: Double { cpuUser + cpuSystem }
    // Memory / storage in bytes.
    var memoryUsed: UInt64 = 0
    var memoryFree: UInt64 = 0
    var memoryTotal: UInt64 = 0
    var storageUsed: UInt64 = 0
    var storageFree: UInt64 = 0
    var storageTotal: UInt64 = 0
    // Battery.
    var batteryLevel: Float = -1
    var batteryState: UIDevice.BatteryState = .unknown
    var lowPowerMode: Bool = false
    var thermalState: ProcessInfo.ThermalState = .nominal
    // Network speeds in bytes/second.
    var downloadSpeed: Double = 0
    var uploadSpeed: Double = 0
    var wifiDownloadSpeed: Double = 0
    var wifiUploadSpeed: Double = 0
    var cellularDownloadSpeed: Double = 0
    var cellularUploadSpeed: Double = 0
    // Session totals since the reader was created.
    var sessionDownload: UInt64 = 0
    var sessionUpload: UInt64 = 0
    var peakDownload: Double = 0
    var peakUpload: Double = 0
    // External IP (nil until the first successful lookup).
    var externalIP: String?
    // Estimates (see TemperatureEstimator / ChargingEstimator).
    var temperature: Double = 32.0
    var charging: ChargingEstimate?
}

// MARK: - Stateful reader

final class SystemStatsReader {
    private var previousCpu: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
    private var previousNet: (wifiIn: UInt64, wifiOut: UInt64, cellIn: UInt64, cellOut: UInt64)?
    private var previousTime: Date?
    private var sessionDownload: UInt64 = 0
    private var sessionUpload: UInt64 = 0
    private var peakDownload: Double = 0
    private var peakUpload: Double = 0
    private let chargingEstimator = ChargingEstimator()

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
    }

    func read() -> SystemSnapshot {
        let now = Date()
        var snap = SystemSnapshot(date: now)

        // --- CPU ---
        let cpu = Self.readCpuTicks()
        if let cpu, let prev = previousCpu {
            let dUser = Double(cpu.user - prev.user)
            let dSystem = Double(cpu.system - prev.system)
            let dIdle = Double(cpu.idle - prev.idle)
            let dNice = Double(cpu.nice - prev.nice)
            let total = dUser + dSystem + dIdle + dNice
            if total > 0 {
                snap.cpuUser = dUser / total
                snap.cpuSystem = dSystem / total
                snap.cpuIdle = dIdle / total
            }
        }
        if let cpu { previousCpu = cpu }

        // --- Memory ---
        let mem = Self.readMemory()
        snap.memoryUsed = mem.used
        snap.memoryFree = mem.free
        snap.memoryTotal = mem.total

        // --- Storage ---
        let storage = Self.readStorage()
        snap.storageTotal = storage.total
        snap.storageFree = storage.free
        snap.storageUsed = storage.total > storage.free ? storage.total - storage.free : 0

        // --- Battery ---
        let device = UIDevice.current
        snap.batteryLevel = device.batteryLevel
        snap.batteryState = device.batteryState
        snap.lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        snap.thermalState = ProcessInfo.processInfo.thermalState

        // --- Network ---
        let net = Self.readNetworkCounters()
        if let prev = previousNet, let prevTime = previousTime {
            let dt = now.timeIntervalSince(prevTime)
            if dt > 0 {
                let wifiDown = Double(net.wifiIn - prev.wifiIn) / dt
                let wifiUp = Double(net.wifiOut - prev.wifiOut) / dt
                let cellDown = Double(net.cellIn - prev.cellIn) / dt
                let cellUp = Double(net.cellOut - prev.cellOut) / dt
                snap.wifiDownloadSpeed = max(wifiDown, 0)
                snap.wifiUploadSpeed = max(wifiUp, 0)
                snap.cellularDownloadSpeed = max(cellDown, 0)
                snap.cellularUploadSpeed = max(cellUp, 0)
                snap.downloadSpeed = snap.wifiDownloadSpeed + snap.cellularDownloadSpeed
                snap.uploadSpeed = snap.wifiUploadSpeed + snap.cellularUploadSpeed
                sessionDownload += net.wifiIn - prev.wifiIn + net.cellIn - prev.cellIn
                sessionUpload += net.wifiOut - prev.wifiOut + net.cellOut - prev.cellOut
                peakDownload = max(peakDownload, snap.downloadSpeed)
                peakUpload = max(peakUpload, snap.uploadSpeed)
            }
        }
        previousNet = net
        previousTime = now
        snap.sessionDownload = sessionDownload
        snap.sessionUpload = sessionUpload
        snap.peakDownload = peakDownload
        snap.peakUpload = peakUpload

        // --- Temperature estimate ---
        let isCharging = snap.batteryState == .charging || snap.batteryState == .full
        snap.temperature = TemperatureEstimator.estimate(
            cpuLoad: snap.cpuTotal,
            isCharging: isCharging,
            brightness: Double(UIScreen.main.brightness),
            uptimeHours: ProcessInfo.processInfo.systemUptime / 3600,
            thermalState: snap.thermalState
        )

        // --- Charging power estimate ---
        if snap.batteryLevel >= 0 {
            snap.charging = chargingEstimator.record(
                level: snap.batteryLevel,
                isCharging: isCharging,
                date: now
            )
        }

        return snap
    }

    // MARK: - mach / sysctl helpers

    private static func readCpuTicks() -> (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return (
            user: UInt64(info.cpu_ticks.0),
            system: UInt64(info.cpu_ticks.1),
            idle: UInt64(info.cpu_ticks.2),
            nice: UInt64(info.cpu_ticks.3)
        )
    }

    private static func readMemory() -> (used: UInt64, free: UInt64, total: UInt64) {
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return (0, 0, DeviceInfo.totalMemory)
        }
        let page = UInt64(pageSize)
        let free = UInt64(info.free_count) * page
        let used = (UInt64(info.active_count) + UInt64(info.inactive_count) + UInt64(info.wire_count)) * page
        return (used: used, free: free, total: DeviceInfo.totalMemory)
    }

    private static func readStorage() -> (total: UInt64, free: UInt64) {
        guard let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()),
              let total = attrs[.systemSize] as? NSNumber,
              let free = attrs[.systemFreeSize] as? NSNumber else {
            return (0, 0)
        }
        return (total.uint64Value, free.uint64Value)
    }

    private static func readNetworkCounters() -> (wifiIn: UInt64, wifiOut: UInt64, cellIn: UInt64, cellOut: UInt64) {
        var wifiIn: UInt64 = 0, wifiOut: UInt64 = 0
        var cellIn: UInt64 = 0, cellOut: UInt64 = 0
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else {
            return (wifiIn, wifiOut, cellIn, cellOut)
        }
        defer { freeifaddrs(ifap) }
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let ifa = cursor {
            let name = String(cString: ifa.pointee.ifa_name)
            if name == "en0" || name == "pdp_ip0" {
                if let raw = ifa.pointee.ifa_data {
                    let data = raw.assumingMemoryBound(to: if_data.self).pointee
                    let inBytes = UInt64(data.ifi_ibytes)
                    let outBytes = UInt64(data.ifi_obytes)
                    if name == "en0" {
                        wifiIn += inBytes
                        wifiOut += outBytes
                    } else {
                        cellIn += inBytes
                        cellOut += outBytes
                    }
                }
            }
            cursor = ifa.pointee.ifa_next
        }
        return (wifiIn, wifiOut, cellIn, cellOut)
    }
}

// MARK: - Observable monitor (app target)

@MainActor
final class SystemMonitor: ObservableObject {
    @Published private(set) var snapshot = SystemSnapshot()
    @Published private(set) var cpuHistory: [Double] = []
    @Published private(set) var memoryHistory: [Double] = []
    @Published private(set) var downloadHistory: [Double] = []
    @Published private(set) var uploadHistory: [Double] = []

    private let reader = SystemStatsReader()
    private var cancellable: AnyCancellable?
    private var ticks = 0
    private var lastExternalIP: String?

    init() {
        // Warm up the reader so the first published snapshot has real deltas.
        _ = reader.read()
        fetchExternalIP()
        cancellable = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tick()
            }
    }

    private func tick() {
        var snap = reader.read()
        snap.externalIP = lastExternalIP
        snapshot = snap
        ticks += 1
        push(&cpuHistory, snap.cpuTotal)
        let memFraction = snap.memoryTotal > 0 ? Double(snap.memoryUsed) / Double(snap.memoryTotal) : 0
        push(&memoryHistory, memFraction)
        push(&downloadHistory, snap.downloadSpeed)
        push(&uploadHistory, snap.uploadSpeed)
        // Refresh the external IP every 30 ticks; failures are ignored.
        if ticks % 30 == 0 { fetchExternalIP() }
    }

    private func push(_ history: inout [Double], _ value: Double) {
        history.append(value)
        if history.count > 60 { history.removeFirst(history.count - 60) }
    }

    /// External IP via ipify. Failure-tolerant: keeps the last known value.
    private func fetchExternalIP() {
        guard let url = URL(string: "https://api.ipify.org") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data, let ip = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines), !ip.isEmpty else { return }
            Task { @MainActor in
                self?.lastExternalIP = ip
            }
        }.resume()
    }
}
