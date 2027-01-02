import Foundation

/// A day as one list, in the order it happens: what's on your calendar, what you gave a time, and
/// the free stretches between. Until Jan 2 the day's page had them in three lists, so reading what
/// comes after lunch meant looking in all three.
public enum DayEntry: Equatable, Identifiable, Sendable {
    case event(CalendarItem)
    /// Time you gave one of your to-dos, by the to-do's name.
    case yours(CalendarItem, name: String)
    /// Work hours Runa leaves alone, so it's clear why they aren't free.
    case work(DateInterval)
    case free(DateInterval)

    public var start: Date {
        switch self {
        case .event(let item), .yours(let item, _): item.start
        case .work(let time), .free(let time): time.start
        }
    }

    public var end: Date {
        switch self {
        case .event(let item), .yours(let item, _): item.end
        case .work(let time), .free(let time): time.end
        }
    }

    public var id: String {
        let time = Int(start.timeIntervalSince1970)
        switch self {
        case .event(let item): return "event|\(time)|\(item.title)"
        case .yours(_, let name): return "yours|\(time)|\(name)"
        case .work: return "work|\(time)"
        case .free: return "free|\(time)"
        }
    }

    public func isOn(at now: Date) -> Bool { start <= now && now < end }

    /// - Parameters:
    ///   - items: that day's events, without all-day ones.
    ///   - now: what's over by then is left out.
    public static func make(items: [CalendarItem], work: [DateInterval], free: [DateInterval], now: Date) -> [DayEntry] {
        let rows: [DayEntry] = items.map { item in
            item.title.hasPrefix(Agenda.planPrefix) ? .yours(item, name: String(item.title.dropFirst(Agenda.planPrefix.count))) : .event(item)
        } + work.map(DayEntry.work) + free.map(DayEntry.free)
        func order(_ row: DayEntry) -> Int {
            switch row { case .work: 0; case .event: 1; case .yours: 2; case .free: 3 }
        }
        var seen = Set<String>()
        return rows.filter { $0.end > now && seen.insert($0.id).inserted }
            .sorted { $0.start != $1.start ? $0.start < $1.start : order($0) < order($1) }
    }

    /// "30 min", "2h", "1h 30m".
    public static func length(_ time: TimeInterval) -> String {
        let minutes = Int(time / 60)
        return minutes < 60 ? "\(minutes) min" : DayForecast.duration(minutes)
    }

    /// "4 events, 2 to-dos, 5h 30m free."
    public static func summary(_ rows: [DayEntry]) -> String {
        var events = 0, yours = 0, free = 0.0
        for row in rows {
            switch row {
            case .event: events += 1
            case .yours: yours += 1
            case .free(let time): free += time.duration
            case .work: break
            }
        }
        func count(_ number: Int, _ name: String) -> String? { number == 0 ? nil : "\(number) \(name)\(number == 1 ? "" : "s")" }
        let booked = [count(events, "event"), count(yours, "to-do")].compactMap { $0 }
        let all = (booked.isEmpty ? ["Nothing booked"] : booked) + (free >= 30 * 60 ? ["\(length(free)) free"] : [])
        return all.joined(separator: ", ") + "."
    }
}
