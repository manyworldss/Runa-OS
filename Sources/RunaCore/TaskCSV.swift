import Foundation

/// Reads and writes the task log as CSV.
///
/// CSV is the source of truth: plain text you own, readable by Obsidian plugins,
/// spreadsheets and analysis scripts. Some columns (date, start_hour, gap, ratio)
/// are derived and written only for convenience when analysing; reading ignores them.
public enum TaskCSV {
    public static let header = [
        "id", "date", "start_hour", "category", "name",
        "estimate_min", "difficulty_before",
        "start", "end", "actual_min", "difficulty_after",
        "difficulty_gap", "time_ratio",
    ]

    public static func encode(_ records: [TaskRecord], calendar: Calendar = .current) -> String {
        var lines = [header.joined(separator: ",")]
        for record in records {
            let fields: [String] = [
                record.id.uuidString,
                Formats.day(record.start, calendar: calendar),
                String(calendar.component(.hour, from: record.start)),
                record.category,
                record.name,
                String(record.estimateMinutes),
                String(record.difficultyBefore),
                Formats.iso(record.start),
                record.end.map { Formats.iso($0) } ?? "",
                record.actualMinutes.map { String($0) } ?? "",
                record.difficultyAfter.map { String($0) } ?? "",
                record.difficultyGap.map { String($0) } ?? "",
                record.timeRatio.map { String(format: "%.2f", $0) } ?? "",
            ]
            lines.append(fields.map(escape).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Rows that can't be understood are skipped rather than crashing the app.
    public static func decode(_ text: String) -> [TaskRecord] {
        let rows = parse(text)
        guard let head = rows.first else { return [] }
        let column = Dictionary(head.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })

        return rows.dropFirst().compactMap { row -> TaskRecord? in
            func field(_ key: String) -> String? {
                guard let index = column[key], index < row.count else { return nil }
                let value = row[index]
                return value.isEmpty ? nil : value
            }
            guard
                let id = field("id").flatMap({ UUID(uuidString: $0) }),
                let start = field("start").flatMap({ Formats.parseISO($0) }),
                let estimate = field("estimate_min").flatMap({ Int($0) }),
                let before = field("difficulty_before").flatMap({ Int($0) })
            else { return nil }

            return TaskRecord(
                id: id,
                name: field("name") ?? "",
                category: field("category") ?? "",
                estimateMinutes: estimate,
                difficultyBefore: before,
                start: start,
                end: field("end").flatMap { Formats.parseISO($0) },
                actualMinutes: field("actual_min").flatMap { Int($0) },
                difficultyAfter: field("difficulty_after").flatMap { Int($0) }
            )
        }
    }

    static func escape(_ value: String) -> String {
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// A small RFC 4180 parser: quoted fields, doubled quotes, commas and newlines inside quotes.
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let characters = Array(text)
        var index = 0

        func endRow() {
            row.append(field)
            field = ""
            if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
            row = []
        }

        while index < characters.count {
            let character = characters[index]
            if inQuotes {
                if character == "\"" {
                    if index + 1 < characters.count && characters[index + 1] == "\"" {
                        field.append("\"")
                        index += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(character)
                }
            } else {
                switch character {
                case "\"": inQuotes = true
                case ",":
                    row.append(field)
                    field = ""
                case "\n", "\r\n", "\r": endRow()
                default: field.append(character)
                }
            }
            index += 1
        }
        if !field.isEmpty || !row.isEmpty { endRow() }
        return rows
    }
}
