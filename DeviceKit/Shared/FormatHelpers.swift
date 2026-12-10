// FormatHelpers.swift — shared number / byte / time formatting for the
// monitor and tool views. All output is Chinese UI text.
import Foundation

enum FormatHelpers {
    /// Bytes -> "1.23 GB" / "456 MB" / "789 KB" / "12 B".
    static func bytes(_ value: UInt64) -> String {
        let v = Double(value)
        if v >= 1_073_741_824 { return String(format: "%.2f GB", v / 1_073_741_824) }
        if v >= 1_048_576 { return String(format: "%.1f MB", v / 1_048_576) }
        if v >= 1_024 { return String(format: "%.0f KB", v / 1_024) }
        return String(format: "%.0f B", v)
    }

    /// Bytes per second -> "12.3 MB/s".
    static func speed(_ bytesPerSecond: Double) -> String {
        if bytesPerSecond >= 1_073_741_824 { return String(format: "%.2f GB/s", bytesPerSecond / 1_073_741_824) }
        if bytesPerSecond >= 1_048_576 { return String(format: "%.1f MB/s", bytesPerSecond / 1_048_576) }
        if bytesPerSecond >= 1_024 { return String(format: "%.0f KB/s", bytesPerSecond / 1_024) }
        return String(format: "%.0f B/s", bytesPerSecond)
    }

    /// Seconds -> "3天 4小时" / "5小时 12分" / "42秒".
    static func uptime(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        if days > 0 { return "\(days)天 \(hours)小时" }
        if hours > 0 { return "\(hours)小时 \(minutes)分" }
        if minutes > 0 { return "\(minutes)分 \(total % 60)秒" }
        return "\(total)秒"
    }

    /// 0.0-1.0 -> "87%".
    static func percent(_ value: Double) -> String {
        String(format: "%.0f%%", value * 100)
    }

    /// Milliseconds -> "12 ms" / "1.23 s".
    static func latency(_ ms: Double) -> String {
        if ms < 1_000 { return String(format: "%.0f ms", ms) }
        return String(format: "%.2f s", ms / 1_000)
    }
}
