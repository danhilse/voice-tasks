//
//  RelativeDateResolverTests.swift
//  test tasksTests
//

import Foundation
import Testing
@testable import test_tasks

struct RelativeDateResolverTests {
    let cal = Calendar.current

    func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d))!
    }

    func resolve(_ value: String, _ type: ParsedDueDate.DateType, on ref: Date) -> Date? {
        RelativeDateResolver(referenceDate: ref).resolve(ParsedDueDate(type: type, value: value))
    }

    // Wed Nov 11 2026
    var ref: Date { day(2026, 11, 11) }

    @Test func absoluteWithoutYearUsesUpcomingYear() {
        #expect(resolve("January 25", .absolute, on: ref) == day(2027, 1, 25))
        #expect(resolve("December 1st", .absolute, on: ref) == day(2026, 12, 1))
        #expect(resolve("Nov 11", .absolute, on: ref) == day(2026, 11, 11))
        #expect(resolve("1/25", .absolute, on: ref) == day(2027, 1, 25))
    }

    @Test func absoluteWithExplicitYearIsKept() {
        #expect(resolve("1/25/2025", .absolute, on: ref) == day(2025, 1, 25))
        #expect(resolve("January 25th, 2028", .absolute, on: ref) == day(2028, 1, 25))
        #expect(resolve("2026-12-03", .absolute, on: ref) == day(2026, 12, 3))
    }

    @Test func plainWeekdayIsUpcomingOccurrence() {
        #expect(resolve("Monday", .relative, on: ref) == day(2026, 11, 16))
        #expect(resolve("wednesday", .relative, on: ref) == day(2026, 11, 18)) // not today
        #expect(resolve("fri", .relative, on: ref) == day(2026, 11, 13))
    }

    @Test func nextWeekdayIsInFollowingWeek() {
        // Wed Nov 11: next week starts Sun Nov 15 or Mon Nov 16 depending on locale;
        // either way "next Monday" is Nov 16 (5 days), not Nov 23 (double-add bug).
        #expect(resolve("next Monday", .relative, on: ref) == day(2026, 11, 16))
        // Never more than 13 days out
        for name in ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"] {
            let d = resolve("next \(name)", .relative, on: ref)!
            let days = cal.dateComponents([.day], from: ref, to: d).day!
            #expect((1...13).contains(days), "next \(name) -> \(days) days")
        }
    }

    @Test func monthIsNotMistakenForMonday() {
        #expect(resolve("next month", .relative, on: ref) == day(2026, 12, 11))
        #expect(resolve("in 2 months", .relative, on: ref) == day(2027, 1, 11))
        #expect(resolve("sometime", .relative, on: ref) == nil)
    }
}
