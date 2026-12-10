// DeviceKitWidget.swift — home-screen + lock-screen widgets and the
// Dynamic Island live activity UI.
//
// The extension reads system stats DIRECTLY with the same mach /
// FileManager / UIDevice APIs as the app (SystemStatsReader,
// TemperatureEstimator, DeviceInfo, FormatHelpers are compiled into this
// target too). No App Groups: a self-signed app cannot use them.
import SwiftUI
import WidgetKit
import ActivityKit
import UIKit

// MARK: - Timeline

struct DeviceEntry: TimelineEntry {
    var date: Date
    var cpu: Double
    var memoryUsed: UInt64
    var memoryTotal: UInt64
    var batteryLevel: Float
    var batteryState: UIDevice.BatteryState
    var storageUsed: UInt64
    var storageTotal: UInt64
    var temperature: Double
    var uptime: TimeInterval
}

struct DeviceProvider: TimelineProvider {
    // Static reader so CPU / network deltas survive across timeline reloads
    // within the same extension process lifetime.
    private static let reader = SystemStatsReader()

    func placeholder(in context: Context) -> DeviceEntry {
        DeviceEntry(
            date: Date(), cpu: 0.23, memoryUsed: 4_000_000_000, memoryTotal: 8_000_000_000,
            batteryLevel: 0.82, batteryState: .unplugged,
            storageUsed: 120_000_000_000, storageTotal: 256_000_000_000,
            temperature: 35.0, uptime: 86_400
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (DeviceEntry) -> Void) {
        completion(makeEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DeviceEntry>) -> Void) {
        // One entry per minute for the next 15 minutes; WidgetKit may
        // throttle refreshes, so this is best-effort live data.
        var entries: [DeviceEntry] = []
        var date = Date()
        for _ in 0..<15 {
            entries.append(makeEntry(date: date))
            date = date.addingTimeInterval(60)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func makeEntry(date: Date) -> DeviceEntry {
        let snap = Self.reader.read()
        return DeviceEntry(
            date: date,
            cpu: snap.cpuTotal,
            memoryUsed: snap.memoryUsed,
            memoryTotal: snap.memoryTotal,
            batteryLevel: snap.batteryLevel,
            batteryState: snap.batteryState,
            storageUsed: snap.storageUsed,
            storageTotal: snap.storageTotal,
            temperature: snap.temperature,
            uptime: DeviceInfo.uptime
        )
    }
}

// MARK: - Widget bundle

@main
struct DeviceKitWidgetBundle: WidgetBundle {
    var body: some Widget {
        DeviceMonitorWidget()
        DeviceLiveActivityWidget()
    }
}

// MARK: - Home-screen widget

struct DeviceMonitorWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DeviceMonitorWidget", provider: DeviceProvider()) { entry in
            DeviceWidgetView(entry: entry)
        }
        .configurationDisplayName("设备检测")
        .description("实时查看 CPU、内存、电池、存储和温度估算。")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline
        ])
    }
}

struct DeviceWidgetView: View {
    var entry: DeviceEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        if family == .accessoryCircular {
            accessoryCircular
        } else if family == .accessoryRectangular {
            accessoryRectangular
        } else if family == .accessoryInline {
            accessoryInline
        } else if family == .systemSmall {
            smallView
        } else if family == .systemMedium {
            mediumView
        } else {
            largeView
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "cpu")
                    .foregroundColor(.blue)
                Text("CPU")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text(FormatHelpers.percent(entry.cpu))
                    .font(.title3)
                    .fontWeight(.bold)
                    .monospacedDigit()
            }
            row(icon: "thermometer", label: "温度（估算）", value: String(format: "%.1f℃", entry.temperature))
            row(icon: "battery.100", label: "电池", value: entry.batteryLevel >= 0 ? FormatHelpers.percent(Double(entry.batteryLevel)) : "—")
            row(icon: "memorychip", label: "内存", value: "\(FormatHelpers.bytes(entry.memoryUsed)) / \(FormatHelpers.bytes(entry.memoryTotal))")
        }
        .padding()
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("设备检测")
                    .font(.headline)
                Spacer()
                Text(FormatHelpers.percent(entry.cpu))
                    .font(.title2)
                    .fontWeight(.bold)
                    .monospacedDigit()
                Text("CPU")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            statBar(icon: "memorychip", label: "内存", fraction: memoryFraction,
                    value: "\(FormatHelpers.bytes(entry.memoryUsed)) / \(FormatHelpers.bytes(entry.memoryTotal))")
            statBar(icon: "internaldrive", label: "存储", fraction: storageFraction,
                    value: "\(FormatHelpers.bytes(entry.storageUsed)) / \(FormatHelpers.bytes(entry.storageTotal))")
            HStack {
                row(icon: "thermometer", label: "温度（估算）", value: String(format: "%.1f℃", entry.temperature))
                Spacer()
                row(icon: "battery.100", label: "电池", value: entry.batteryLevel >= 0 ? FormatHelpers.percent(Double(entry.batteryLevel)) : "—")
                Spacer()
                row(icon: "clock", label: "运行", value: FormatHelpers.uptime(entry.uptime))
            }
        }
        .padding()
    }

    private var largeView: some View {
        VStack(alignment: .leading, spacing: 10) {
            mediumView
            Divider()
            HStack {
                row(icon: "iphone", label: "设备", value: DeviceInfo.modelName)
                Spacer()
                row(icon: "cpu", label: "芯片", value: DeviceInfo.chipName)
            }
            HStack {
                row(icon: "memorychip", label: "总内存", value: FormatHelpers.bytes(entry.memoryTotal))
                Spacer()
                row(icon: "internaldrive", label: "可用存储", value: FormatHelpers.bytes(entry.storageTotal - entry.storageUsed))
            }
            Text("温度为估算值，仅供参考。")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding()
    }

    private var accessoryCircular: some View {
        Gauge(value: entry.cpu, in: 0...1) {
            Text("CPU")
                .font(.caption2)
        } currentValueLabel: {
            Text(FormatHelpers.percent(entry.cpu))
                .font(.caption)
                .fontWeight(.semibold)
        }
        .gaugeStyle(.accessoryCircular)
    }

    private var accessoryRectangular: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: "%.1f℃", entry.temperature))
                    .font(.headline)
                Text("温度（估算）")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.batteryLevel >= 0 ? FormatHelpers.percent(Double(entry.batteryLevel)) : "—")
                    .font(.headline)
                Text("电池")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var accessoryInline: some View {
        Text("CPU \(FormatHelpers.percent(entry.cpu)) · \(String(format: "%.1f℃", entry.temperature))")
    }

    private var memoryFraction: Double {
        entry.memoryTotal > 0 ? Double(entry.memoryUsed) / Double(entry.memoryTotal) : 0
    }

    private var storageFraction: Double {
        entry.storageTotal > 0 ? Double(entry.storageUsed) / Double(entry.storageTotal) : 0
    }

    private func row(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundColor(.secondary)
            Text(label)
                .foregroundColor(.secondary)
            Text(value)
                .fontWeight(.medium)
                .monospacedDigit()
        }
        .font(.caption)
    }

    private func statBar(icon: String, label: String, fraction: Double, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(.secondary)
                Text(label)
                    .foregroundColor(.secondary)
                Spacer()
                Text(value)
                    .monospacedDigit()
            }
            .font(.caption)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(.systemGray5))
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.blue)
                        .frame(width: max(geo.size.width * CGFloat(min(max(fraction, 0), 1)), 0))
                }
            }
            .frame(height: 6)
        }
    }
}

// MARK: - Live Activity (Dynamic Island)

struct DeviceLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DeviceActivityAttributes.self) { context in
            // Lock screen / banner.
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("CPU \(FormatHelpers.percent(context.state.cpuUsage))")
                        .font(.headline)
                    Text("温度 \(String(format: "%.1f℃", context.state.temperature))（估算）")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("↓ \(FormatHelpers.speed(context.state.downloadSpeed))")
                        .font(.subheadline)
                        .monospacedDigit()
                    Text("↑ \(FormatHelpers.speed(context.state.uploadSpeed))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("CPU \(FormatHelpers.percent(context.state.cpuUsage))")
                            .font(.headline)
                        Text(String(format: "%.1f℃", context.state.temperature))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("↓ \(FormatHelpers.speed(context.state.downloadSpeed))")
                            .font(.subheadline)
                            .monospacedDigit()
                        Text("↑ \(FormatHelpers.speed(context.state.uploadSpeed))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        if context.state.batteryLevel >= 0 {
                            Text("电池 \(FormatHelpers.percent(context.state.batteryLevel))")
                        }
                        Spacer()
                        Text("温度为估算值")
                            .foregroundColor(.secondary)
                    }
                    .font(.caption)
                }
            } compactLeading: {
                Text("CPU \(FormatHelpers.percent(context.state.cpuUsage))")
                    .font(.caption2)
            } compactTrailing: {
                Text(String(format: "%.0f℃", context.state.temperature))
                    .font(.caption2)
            } minimal: {
                Image(systemName: "gauge.with.needle")
            }
        }
    }
}
