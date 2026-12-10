// ContentView.swift — tab bar: 监控 / 设备.
// (Tools tab and its 18 tools are deferred to 1.1; see RELEASE-1.0.0.md.)
import SwiftUI

struct ContentView: View {
    @StateObject private var monitor = SystemMonitor()

    var body: some View {
        TabView {
            MonitorView(monitor: monitor)
                .tabItem {
                    Label("监控", systemImage: "gauge.with.needle")
                }
            DeviceInfoView(monitor: monitor)
                .tabItem {
                    Label("设备", systemImage: "iphone")
                }
        }
    }
}
