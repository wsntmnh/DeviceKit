// MonitorView.swift — live monitor tab, refreshed once per second.
// Cards: CPU (with 60-point history chart), memory, storage, battery,
// network speed, temperature estimate, charging power estimate, plus the
// Dynamic Island live activity switch.
//
// Temperature and charging power are ESTIMATES and are labelled as such
// everywhere they appear; iOS exposes neither a temperature sensor nor a
// charging-wattage API to third-party apps.
import SwiftUI

struct MonitorView: View {
    @ObservedObject var monitor: SystemMonitor
    @StateObject private var liveActivity = LiveActivityManager()

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    liveActivityCard
                    cpuCard
                    memoryCard
                    storageCard
                    batteryCard
                    networkCard
                    temperatureCard
                    chargingCard
                }
                .padding()
            }
            .navigationTitle("监控")
        }
    }

    // MARK: - Live Activity

    private var liveActivityCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("灵动岛实时活动")
                    .font(.headline)
                Text("锁屏和灵动岛显示 CPU / 温度 / 网速")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if liveActivity.isSupported {
                if liveActivity.isActive {
                    Button("停止") { liveActivity.stop() }
                        .buttonStyle(.bordered)
                } else {
                    Button("开启") { liveActivity.start(snapshot: monitor.snapshot) }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                Text("当前设备不支持")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
        .onChange(of: monitor.snapshot.date) { _, _ in
            if liveActivity.isActive {
                liveActivity.update(snapshot: monitor.snapshot)
            }
        }
    }

    // MARK: - CPU

    private var cpuCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            cardHeader(title: "CPU 占用", icon: "cpu", value: FormatHelpers.percent(monitor.snapshot.cpuTotal))
            HistoryChart(values: monitor.cpuHistory, color: .blue)
                .frame(height: 64)
            HStack {
                legendDot(color: .blue, label: "用户 \(FormatHelpers.percent(monitor.snapshot.cpuUser))")
                legendDot(color: .orange, label: "系统 \(FormatHelpers.percent(monitor.snapshot.cpuSystem))")
                legendDot(color: .gray, label: "空闲 \(FormatHelpers.percent(monitor.snapshot.cpuIdle))")
            }
            .font(.caption)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    // MARK: - Memory

    private var memoryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            cardHeader(
                title: "内存",
                icon: "memorychip",
                value: "\(FormatHelpers.bytes(monitor.snapshot.memoryUsed)) / \(FormatHelpers.bytes(monitor.snapshot.memoryTotal))"
            )
            UsageBar(fraction: memoryFraction, color: .green)
            HistoryChart(values: monitor.memoryHistory, color: .green)
                .frame(height: 48)
            Text("已用 \(FormatHelpers.bytes(monitor.snapshot.memoryUsed)) · 空闲 \(FormatHelpers.bytes(monitor.snapshot.memoryFree))")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    private var memoryFraction: Double {
        let total = monitor.snapshot.memoryTotal
        guard total > 0 else { return 0 }
        return Double(monitor.snapshot.memoryUsed) / Double(total)
    }

    // MARK: - Storage

    private var storageCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            cardHeader(
                title: "存储空间",
                icon: "internaldrive",
                value: "\(FormatHelpers.bytes(monitor.snapshot.storageUsed)) / \(FormatHelpers.bytes(monitor.snapshot.storageTotal))"
            )
            UsageBar(fraction: storageFraction, color: .purple)
            Text("可用 \(FormatHelpers.bytes(monitor.snapshot.storageFree))")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    private var storageFraction: Double {
        let total = monitor.snapshot.storageTotal
        guard total > 0 else { return 0 }
        return Double(monitor.snapshot.storageUsed) / Double(total)
    }

    // MARK: - Battery

    private var batteryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("电池", systemImage: "battery.100")
                    .font(.headline)
                Spacer()
                if monitor.snapshot.batteryLevel >= 0 {
                    Text(FormatHelpers.percent(Double(monitor.snapshot.batteryLevel)))
                        .font(.title3)
                        .fontWeight(.semibold)
                } else {
                    Text("—")
                        .font(.title3)
                }
            }
            UsageBar(fraction: max(Double(monitor.snapshot.batteryLevel), 0), color: .green)
            HStack {
                Text("状态：\(batteryStateText)")
                Spacer()
                if monitor.snapshot.lowPowerMode {
                    Text("低电量模式")
                        .foregroundColor(.orange)
                }
                Text("散热：\(thermalStateText)")
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    private var batteryStateText: String {
        if monitor.snapshot.batteryState == .charging { return "充电中" }
        if monitor.snapshot.batteryState == .full { return "已充满" }
        if monitor.snapshot.batteryState == .unplugged { return "未充电" }
        return "未知"
    }

    private var thermalStateText: String {
        if monitor.snapshot.thermalState == .nominal { return "正常" }
        if monitor.snapshot.thermalState == .fair { return "一般" }
        if monitor.snapshot.thermalState == .serious { return "偏热" }
        if monitor.snapshot.thermalState == .critical { return "过热" }
        return "未知"
    }

    // MARK: - Network

    private var networkCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("网速", systemImage: "wifi")
                    .font(.headline)
                Spacer()
                if let ip = monitor.snapshot.externalIP {
                    Text("外网 IP \(ip)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            HStack(spacing: 16) {
                speedBlock(label: "下载", speed: monitor.snapshot.downloadSpeed, icon: "arrow.down")
                speedBlock(label: "上传", speed: monitor.snapshot.uploadSpeed, icon: "arrow.up")
            }
            Divider()
            HStack {
                Text("Wi-Fi ↓ \(FormatHelpers.speed(monitor.snapshot.wifiDownloadSpeed)) ↑ \(FormatHelpers.speed(monitor.snapshot.wifiUploadSpeed))")
                Spacer()
                Text("蜂窝 ↓ \(FormatHelpers.speed(monitor.snapshot.cellularDownloadSpeed)) ↑ \(FormatHelpers.speed(monitor.snapshot.cellularUploadSpeed))")
            }
            .font(.caption)
            .foregroundColor(.secondary)
            HStack {
                Text("本节流量 ↓ \(FormatHelpers.bytes(monitor.snapshot.sessionDownload)) ↑ \(FormatHelpers.bytes(monitor.snapshot.sessionUpload))")
                Spacer()
                Text("峰值 ↓ \(FormatHelpers.speed(monitor.snapshot.peakDownload))")
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    private func speedBlock(label: String, speed: Double, icon: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(FormatHelpers.speed(speed))
                    .font(.headline)
                    .monospacedDigit()
            }
        }
    }

    // MARK: - Temperature (estimate)

    private var temperatureCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("温度（估算）", systemImage: "thermometer")
                    .font(.headline)
                Spacer()
                Text(String(format: "%.1f℃", monitor.snapshot.temperature))
                    .font(.title3)
                    .fontWeight(.semibold)
                Text(TemperatureEstimator.levelLabel(for: monitor.snapshot.temperature))
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(levelColor.opacity(0.2))
                    .foregroundColor(levelColor)
                    .cornerRadius(8)
            }
            UsageBar(fraction: (monitor.snapshot.temperature - 30) / 18, color: levelColor)
            Text(TemperatureEstimator.disclaimer)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    private var levelColor: Color {
        let level = TemperatureEstimator.level(for: monitor.snapshot.temperature)
        if level <= 2 { return .green }
        if level <= 3 { return .yellow }
        if level <= 4 { return .orange }
        return .red
    }

    // MARK: - Charging power (estimate)

    private var chargingCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("充电功率（估算）", systemImage: "bolt.fill")
                    .font(.headline)
                Spacer()
                if let charging = monitor.snapshot.charging {
                    Text(String(format: "%.1f W", charging.watts))
                        .font(.title3)
                        .fontWeight(.semibold)
                    Text(charging.tier)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.blue.opacity(0.2))
                        .foregroundColor(.blue)
                        .cornerRadius(8)
                } else {
                    if monitor.snapshot.batteryState == .charging || monitor.snapshot.batteryState == .full {
                        Text("估算中…")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        Text("未充电")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
            }
            Text("根据充电时电量上升速度与本机电池容量推算，需充电几分钟后才有稳定数值，仅供参考。")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    // MARK: - Shared bits

    private func cardHeader(title: String, icon: String, value: String) -> some View {
        HStack {
            Label(title, systemImage: icon)
                .font(.headline)
            Spacer()
            Text(value)
                .font(.title3)
                .fontWeight(.semibold)
                .monospacedDigit()
        }
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
        }
    }
}

// MARK: - 60-point history chart (custom Path, no third-party charts)

struct HistoryChart: View {
    var values: [Double]
    var color: Color

    var body: some View {
        GeometryReader { geo in
            Path { path in
                guard values.count > 1 else { return }
                let maxValue = max(values.max() ?? 0, 0.05)
                let width = geo.size.width
                let height = geo.size.height
                let stepX = width / CGFloat(values.count - 1)
                for (index, value) in values.enumerated() {
                    let x = CGFloat(index) * stepX
                    let y = height - CGFloat(value / maxValue) * height
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
                // Close the shape along the bottom for a filled area.
                path.addLine(to: CGPoint(x: width, y: height))
                path.addLine(to: CGPoint(x: 0, y: height))
                path.closeSubpath()
            }
            .fill(color.opacity(0.25))
            Path { path in
                guard values.count > 1 else { return }
                let maxValue = max(values.max() ?? 0, 0.05)
                let width = geo.size.width
                let height = geo.size.height
                let stepX = width / CGFloat(values.count - 1)
                for (index, value) in values.enumerated() {
                    let x = CGFloat(index) * stepX
                    let y = height - CGFloat(value / maxValue) * height
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(color, lineWidth: 1.5)
        }
    }
}

// MARK: - Usage bar

struct UsageBar: View {
    var fraction: Double
    var color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(.systemGray5))
                RoundedRectangle(cornerRadius: 4)
                    .fill(color)
                    .frame(width: max(geo.size.width * CGFloat(min(max(fraction, 0), 1)), 0))
            }
        }
        .frame(height: 8)
    }
}
