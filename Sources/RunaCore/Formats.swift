import Foundation

/// Small, locale-independent formatting helpers shared by storage and UI.
public enum Formats {
    /// ISO 8601 with the local UTC offset, e.g. 2026-12-05T10:05:00-05:00.
    public static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    public static func parseISO(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }

    /// yyyy-MM-dd in the given calendar's time zone.
    public static func day(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// A time as people read it: "9 AM", "2:30 PM" where the person's region uses a
    /// 12-hour clock (the iPhone's 24-Hour Time setting is respected), "14:30" otherwise.
    public static func time(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0, minute = parts.minute ?? 0
        guard uses12Hour(calendar) else { return String(format: "%02d:%02d", hour, minute) }
        return bare(hour: hour, minute: minute) + " " + (hour < 12 ? calendar.amSymbol : calendar.pmSymbol)
    }

    /// A span of time: "2–4 PM", "11 AM–1 PM", "2:30–4 PM"; "14:00–16:00" on a 24-hour clock.
    public static func range(_ start: Date, _ end: Date, calendar: Calendar) -> String {
        guard uses12Hour(calendar) else { return "\(time(start, calendar: calendar))–\(time(end, calendar: calendar))" }
        let a = calendar.dateComponents([.hour, .minute], from: start)
        let b = calendar.dateComponents([.hour, .minute], from: end)
        if ((a.hour ?? 0) < 12) == ((b.hour ?? 0) < 12) {
            return bare(hour: a.hour ?? 0, minute: a.minute ?? 0) + "–" + time(end, calendar: calendar)
        }
        return "\(time(start, calendar: calendar))–\(time(end, calendar: calendar))"
    }

    /// A whole hour of the day, e.g. for settings: "7 PM", or "19:00".
    public static func hour(_ hour: Int, calendar: Calendar) -> String {
        let midnight = calendar.startOfDay(for: Date())
        return time(calendar.date(byAdding: .hour, value: hour % 24, to: midnight) ?? midnight, calendar: calendar)
    }

    /// HH:mm, 24-hour, for exported files (the Mac's Markdown and CSV), never for display.
    public static func time24(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    /// "Dec 15" or "15 Dec", whichever way round your phone writes it. Until Dec 24 it was
    /// always "15 Dec", under a page headed "Tuesday, December 8".
    static func shortDate(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.day, .month], from: date)
        let day = "\(parts.day ?? 0)", month = calendar.shortMonthSymbols[(parts.month ?? 1) - 1]
        let order = DateFormatter.dateFormat(fromTemplate: "MMMd", options: 0, locale: calendar.locale ?? .current) ?? "MMM d"
        return order.hasPrefix("d") ? "\(day) \(month)" : "\(month) \(day)"
    }

    static func uses12Hour(_ calendar: Calendar) -> Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: calendar.locale ?? .current) ?? ""
        return format.contains("a")
    }

    /// "9", "2:30": the hour without AM/PM.
    private static func bare(hour: Int, minute: Int) -> String {
        let h = hour % 12 == 0 ? 12 : hour % 12
        return minute == 0 ? "\(h)" : String(format: "%d:%02d", h, minute)
    }

    /// Elapsed time as M:SS, or H:MM:SS past an hour.
    public static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }
}
