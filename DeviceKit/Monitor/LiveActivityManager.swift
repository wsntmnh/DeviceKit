// LiveActivityManager.swift — start / update / stop the Dynamic Island
// live activity from the Monitor tab. Updates are throttled to every 2 s
// because ActivityKit rate-limits content updates.
import Foundation
import ActivityKit

@MainActor
final class LiveActivityManager: ObservableObject {
    @Published private(set) var isActive = false

    private var activity: Activity<DeviceActivityAttributes>?
    private var tickCount = 0

    var isSupported: Bool {
        if #available(iOS 16.2, *) {
            return ActivityAuthorizationInfo().areActivitiesEnabled
        }
        return false
    }

    func start(snapshot: SystemSnapshot) {
        guard isSupported else { return }
        guard activity == nil else { return }
        let attributes = DeviceActivityAttributes(deviceName: DeviceInfo.modelName)
        let state = Self.contentState(from: snapshot)
        do {
            activity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: nil)
            )
            isActive = true
            tickCount = 0
        } catch {
            // Live Activities can be denied by the system; stay silent.
            isActive = false
        }
    }

    /// Called on every monitor tick; actually pushes an update every 2 ticks.
    func update(snapshot: SystemSnapshot) {
        guard let activity else { return }
        tickCount += 1
        guard tickCount % 2 == 0 else { return }
        Task {
            await activity.update(.init(state: Self.contentState(from: snapshot), staleDate: nil))
        }
    }

    func stop() {
        guard let activity else { return }
        Task {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        self.activity = nil
        isActive = false
    }

    private static func contentState(from snapshot: SystemSnapshot) -> DeviceActivityAttributes.ContentState {
        DeviceActivityAttributes.ContentState(
            cpuUsage: snapshot.cpuTotal,
            temperature: snapshot.temperature,
            downloadSpeed: snapshot.downloadSpeed,
            uploadSpeed: snapshot.uploadSpeed,
            batteryLevel: Double(snapshot.batteryLevel)
        )
    }
}
