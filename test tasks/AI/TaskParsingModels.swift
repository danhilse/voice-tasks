//
//  TaskParsingModels.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import Foundation
import FoundationModels

/// Priority level for parsed tasks
@Generable
enum ParsedPriority: String, CaseIterable {
    case low
    case medium
    case high

    /// Convert to the Int16 value used by Core Data TaskEntity
    var toInt16: Int16 {
        switch self {
        case .low: return 0
        case .medium: return 1
        case .high: return 2
        }
    }
}

/// Represents a due date that can be either absolute or relative
@Generable
struct ParsedDueDate {
    @Guide(description: "The type of date: 'absolute' for specific dates like 'January 25' or '1/25', 'relative' for phrases like 'tomorrow' or 'next week'")
    var type: DateType

    @Guide(description: "For absolute dates: the date string as provided (e.g., 'January 25', '1/25/2026'). For relative dates: the relative phrase (e.g., 'tomorrow', 'next monday', 'in 3 days')")
    var value: String

    @Generable
    enum DateType: String {
        case absolute
        case relative
    }
}

/// A single task parsed from user input
@Generable
struct ParsedTask {
    @Guide(description: "The task title - a clear, concise description of what needs to be done. Clean up the text but preserve the essential meaning.")
    var title: String

    @Guide(description: "The priority level. Default to medium if not explicitly stated. Use high for words like 'urgent', 'ASAP', 'important', 'critical'.")
    var priority: ParsedPriority

    @Guide(description: "The due date if mentioned. Set to nil if no date or timeframe is specified.")
    var dueDate: ParsedDueDate?
}

/// Container for multiple parsed tasks
@Generable
struct ParsedTaskList {
    @Guide(description: "Array of tasks extracted from the user's input. Each distinct task should be a separate item.")
    var tasks: [ParsedTask]
}
