//
//  RelativeDateResolver.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import Foundation

/// Resolves ParsedDueDate values into actual Date objects
struct RelativeDateResolver {
    private let calendar = Calendar.current
    private let today: Date

    init(referenceDate: Date = Date()) {
        self.today = calendar.startOfDay(for: referenceDate)
    }

    /// Resolve a ParsedDueDate to an actual Date
    /// - Parameter parsedDate: The parsed date from AI output
    /// - Returns: A resolved Date, or nil if the date couldn't be parsed
    func resolve(_ parsedDate: ParsedDueDate?) -> Date? {
        guard let parsedDate = parsedDate else { return nil }

        switch parsedDate.type {
        case .absolute:
            return resolveAbsoluteDate(parsedDate.value)
        case .relative:
            return resolveRelativeDate(parsedDate.value)
        }
    }

    // MARK: - Absolute Date Resolution

    /// Formats that include a year. The parsed date is used as-is.
    private static let formattersWithYear: [DateFormatter] = makeFormatters([
        "MMMM d, yyyy",     // January 25, 2026
        "MMMM d yyyy",      // January 25 2026
        "MMM d, yyyy",      // Jan 25, 2026
        "MMM d yyyy",       // Jan 25 2026
        "M/d/yyyy",         // 1/25/2026
        "M/d/yy",           // 1/25/26
        "yyyy-MM-dd",       // 2026-01-25
    ])

    /// Formats without a year. Only month and day are taken from the parse;
    /// the year is the next occurrence on or after today.
    private static let formattersWithoutYear: [DateFormatter] = makeFormatters([
        "MMMM d",           // January 25
        "MMM d",            // Jan 25
        "M/d",              // 1/25
    ])

    private static func makeFormatters(_ formats: [String]) -> [DateFormatter] {
        formats.map { format in
            let formatter = DateFormatter()
            formatter.dateFormat = format
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.isLenient = false
            return formatter
        }
    }

    private func resolveAbsoluteDate(_ value: String) -> Date? {
        // Strip ordinal suffixes: "January 25th" -> "January 25"
        let cleaned = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"(\d+)(st|nd|rd|th)\b"#, with: "$1",
                                  options: [.regularExpression, .caseInsensitive])

        for formatter in Self.formattersWithYear {
            if let date = formatter.date(from: cleaned) {
                return calendar.startOfDay(for: date)
            }
        }

        for formatter in Self.formattersWithoutYear {
            if let parsed = formatter.date(from: cleaned) {
                let parts = formatter.calendar.dateComponents([.month, .day], from: parsed)
                let thisYear = calendar.component(.year, from: today)
                var components = DateComponents(year: thisYear, month: parts.month, day: parts.day)
                guard let candidate = calendar.date(from: components) else { return nil }
                if candidate >= today {
                    return candidate
                }
                components.year = thisYear + 1
                return calendar.date(from: components)
            }
        }

        return nil
    }

    // MARK: - Relative Date Resolution

    private func resolveRelativeDate(_ value: String) -> Date? {
        let lowercased = value.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        // Today
        if lowercased == "today" {
            return today
        }

        // Tomorrow
        if lowercased == "tomorrow" {
            return calendar.date(byAdding: .day, value: 1, to: today)
        }

        // Yesterday (probably means today or tomorrow in context)
        if lowercased == "yesterday" {
            return today
        }

        // Next week
        if lowercased == "next week" {
            return calendar.date(byAdding: .weekOfYear, value: 1, to: today)
        }

        // Next month
        if lowercased == "next month" {
            return calendar.date(byAdding: .month, value: 1, to: today)
        }

        // End of week (Friday)
        if lowercased == "end of week" || lowercased == "end of the week" {
            return upcomingWeekday(.friday)
        }

        // End of month
        if lowercased == "end of month" || lowercased == "end of the month" {
            guard let range = calendar.range(of: .day, in: .month, for: today),
                  let lastDay = calendar.date(bySetting: .day, value: range.count, of: today) else {
                return nil
            }
            return lastDay
        }

        // "In X days/weeks/months"
        if let match = lowercased.firstMatch(of: /in (\d+) days?\b/), let days = Int(match.1) {
            return calendar.date(byAdding: .day, value: days, to: today)
        }

        if let match = lowercased.firstMatch(of: /in (\d+) weeks?\b/), let weeks = Int(match.1) {
            return calendar.date(byAdding: .weekOfYear, value: weeks, to: today)
        }

        if let match = lowercased.firstMatch(of: /in (\d+) months?\b/), let months = Int(match.1) {
            return calendar.date(byAdding: .month, value: months, to: today)
        }

        // Weekday names: "Monday", "this Monday", "next Monday"
        let words = lowercased.split(whereSeparator: { !$0.isLetter }).map(String.init)
        if let weekday = words.lazy.compactMap({ Self.weekdayNames[$0] }).first {
            if words.contains("next") {
                return weekdayInNextWeek(weekday)
            }
            return upcomingWeekday(weekday)
        }

        return nil
    }

    private enum Weekday: Int {
        case sunday = 1
        case monday = 2
        case tuesday = 3
        case wednesday = 4
        case thursday = 5
        case friday = 6
        case saturday = 7
    }

    /// Whole-word weekday names and abbreviations.
    private static let weekdayNames: [String: Weekday] = [
        "sunday": .sunday, "sun": .sunday,
        "monday": .monday, "mon": .monday,
        "tuesday": .tuesday, "tue": .tuesday, "tues": .tuesday,
        "wednesday": .wednesday, "wed": .wednesday,
        "thursday": .thursday, "thu": .thursday, "thur": .thursday, "thurs": .thursday,
        "friday": .friday, "fri": .friday,
        "saturday": .saturday, "sat": .saturday,
    ]

    /// The next occurrence of the weekday, 1–7 days from today (never today itself).
    private func upcomingWeekday(_ target: Weekday) -> Date? {
        let currentWeekday = calendar.component(.weekday, from: today)
        var daysToAdd = target.rawValue - currentWeekday
        if daysToAdd <= 0 {
            daysToAdd += 7
        }
        return calendar.date(byAdding: .day, value: daysToAdd, to: today)
    }

    /// "next <weekday>": that weekday in the following calendar week
    /// (respecting the locale's first day of the week).
    private func weekdayInNextWeek(_ target: Weekday) -> Date? {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today),
              let nextWeekStart = calendar.date(byAdding: .weekOfYear, value: 1, to: thisWeek.start) else {
            return nil
        }
        let startWeekday = calendar.component(.weekday, from: nextWeekStart)
        let offset = (target.rawValue - startWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: offset, to: nextWeekStart)
    }
}
