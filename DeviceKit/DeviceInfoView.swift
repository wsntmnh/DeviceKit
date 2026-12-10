// DeviceInfoView.swift — 设备 tab: static device identity plus live
// battery / thermal / storage values from the shared monitor.
import SwiftUI

struct DeviceInfoView: View {
    @ObservedObject var monitor: SystemMonitor

    var body: some View {
        NavigationStack {
            List {
                Section("设备") {
                    row(label: "型号", value: DeviceInfo.modelName)
                    row(label: "硬件标识", value: DeviceInfo.modelIdentifier)
                    row(label: "芯片", value: DeviceInfo.chipName)
                    row(label: "系统版本", value: "iOS \(DeviceInfo.systemVersion)")
                    row(label: "运行时间", value: FormatHelpers.uptime(DeviceInfo.uptime))
                }
                Section("屏幕") {
                    row(label: "分辨率", value: "\(DeviceInfo.screenResolution) px")
                    row(label: "PPI", value: DeviceInfo.screenPPI)
                    row(label: "缩放倍率", value: String(format: "%.0fx", DeviceInfo.screenScale))
                }
                Section("内存与存储") {
                    row(label: "总内存", value: FormatHelpers.bytes(DeviceInfo.totalMemory))
                    row(label: "已用内存", value: FormatHelpers.bytes(monitor.snapshot.memoryUsed))
                    row(label: "总存储", value: FormatHelpers.bytes(monitor.snapshot.storageTotal))
                    row(label: "可用存储", value: FormatHelpers.bytes(monitor.snapshot.storageFree))
                }
                Section("电池") {
                    if monitor.snapshot.batteryLevel >= 0 {
                        row(label: "电量", value: FormatHelpers.percent(Double(monitor.snapshot.batteryLevel)))
                    } else {
                        row(label: "电量", value: "未知")
                    }
                    row(label: "状态", value: batteryStateText)
                    row(label: "低电量模式", value: monitor.snapshot.lowPowerMode ? "开启" : "关闭")
                    row(label: "散热状态", value: thermalStateText)
                }
                Section("网络") {
                    if let ip = monitor.snapshot.externalIP {
                        row(label: "外网 IP", value: ip)
                    } else {
                        row(label: "外网 IP", value: "获取中…")
                    }
                }
                Section {
                    Text("温度为估算值：iOS 不向第三方 App 开放硬件温度传感器，温度以 32℃ 为基准，结合 CPU 负载、充电状态、屏幕亮度和运行时长推算，仅供参考。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("设备")
        }
    }

    private func row(label: String, value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.trailing)
        }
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
}
