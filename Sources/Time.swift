import Foundation

/// "2h 15m", "45m" or "30s".
func shortTime(_ seconds: TimeInterval) -> String {
    if seconds < 60 { return "\(max(0, Int(seconds.rounded(.up))))s" }
    let minutes = Int((seconds / 60).rounded(.up))
    let hours = minutes / 60, rest = minutes % 60
    return hours == 0 ? "\(rest)m" : rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
}

/// "2:14:09" or "14:09".
func exactTime(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds.rounded(.up)))
    let hours = total / 3600, minutes = total % 3600 / 60, rest = total % 60
    return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
}

/// Reads a list like "15m, 1h, 1h 30m" into seconds. A plain number means minutes. Anything else is skipped.
func parseTimes(_ text: String) -> [TimeInterval] {
    let times = text.lowercased().split(separator: ",").compactMap { entry -> TimeInterval? in
        guard let match = entry.wholeMatch(of: #/\s*(?:(\d+(?:\.\d+)?)\s*h)?\s*(?:(\d+)\s*m?)?\s*/#) else { return nil }
        let hours = match.1.flatMap { Double($0) } ?? 0, minutes = match.2.flatMap { Double($0) } ?? 0
        let seconds = hours * 3600 + minutes * 60
        return seconds > 0 && seconds <= 7 * 86400 ? seconds : nil
    }
    return Array(Set(times)).sorted()
}

/// How full the cup and the bar are for an amount of time. Every chosen time gets the same width, with "until stopped" last.
enum Pour {
    static func level(_ seconds: TimeInterval, times: [TimeInterval]) -> Double {
        if seconds == .infinity { return 1 }
        let marks = [0] + times
        guard let next = marks.indices.dropFirst().first(where: { marks[$0] >= seconds }) else { return Double(times.count) / Double(times.count + 1) }
        let share = max(0, seconds - marks[next - 1]) / (marks[next] - marks[next - 1])
        return (Double(next - 1) + share) / Double(times.count + 1)
    }

    /// The time for a level, in steps of 5 minutes, or 15 above two hours. Infinity means until stopped.
    static func time(_ level: Double, times: [TimeInterval]) -> TimeInterval {
        let marks = [0] + times
        let place = max(0, level * Double(times.count + 1))
        if place > Double(times.count) + 0.4 { return .infinity }
        let index = min(times.count - 1, Int(place))
        let seconds = marks[index] + min(1, place - Double(index)) * (marks[index + 1] - marks[index])
        let step: TimeInterval = seconds > 7200 ? 900 : 300
        return min(times.last ?? step, max(min(step, times.first ?? step), (seconds / step).rounded() * step))
    }
}
