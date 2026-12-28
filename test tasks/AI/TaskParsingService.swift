//
//  TaskParsingService.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import Foundation
import FoundationModels

/// Errors that can occur during task parsing
enum TaskParsingError: LocalizedError {
    case modelNotAvailable
    case parsingFailed(String)
    case noTasksFound
    case emptyInput

    var errorDescription: String? {
        switch self {
        case .modelNotAvailable:
            return "Apple Intelligence is not available on this device. Please ensure you're running iOS 26 or later with Apple Intelligence enabled."
        case .parsingFailed(let message):
            return "Failed to parse tasks: \(message)"
        case .noTasksFound:
            return "No tasks could be identified in the provided text. Try describing your tasks more clearly."
        case .emptyInput:
            return "Please enter some text describing your tasks."
        }
    }
}

/// Service that uses Apple Foundation Models to parse natural language into tasks
@MainActor
class TaskParsingService {
    private var session: LanguageModelSession?

    private let systemInstructions = """
    You are a task extraction assistant. Your job is to parse natural language input and extract individual tasks.

    Guidelines:
    - Extract each distinct task as a separate item
    - Clean up the task titles to be clear and actionable (e.g., "buy groceries" becomes "Buy groceries")
    - Identify priority from context:
      - Words like "urgent", "ASAP", "important", "critical", "high priority" → high
      - Words like "low priority", "whenever", "eventually", "no rush" → low
      - Default to medium if no priority indicators
    - Extract due dates when mentioned:
      - Relative dates: "tomorrow", "next week", "in 3 days", "next Monday"
      - Absolute dates: "January 25", "1/25", "Jan 25th"
    - If text doesn't contain any identifiable tasks, return an empty array
    - Handle lists (comma-separated, bullet points, numbered) by extracting each item

    Examples:
    Input: "Buy groceries tomorrow, urgent meeting Monday"
    Output: Two tasks - "Buy groceries" (medium, due: tomorrow) and "Urgent meeting" (high, due: Monday)

    Input: "Call dentist next week, send report ASAP"
    Output: Two tasks - "Call dentist" (medium, due: next week) and "Send report" (high, no date)
    """

    /// Check if the AI model is available on this device
    func checkAvailability() -> Bool {
        let availability = SystemLanguageModel.default.availability
        switch availability {
        case .available:
            return true
        case .unavailable:
            return false
        @unknown default:
            return false
        }
    }

    /// Parse natural language text into a list of tasks
    /// - Parameter text: The user's input text describing tasks
    /// - Returns: An array of parsed tasks
    /// - Throws: TaskParsingError if parsing fails
    func parseTasks(from text: String) async throws -> [ParsedTask] {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedText.isEmpty else {
            throw TaskParsingError.emptyInput
        }

        guard checkAvailability() else {
            throw TaskParsingError.modelNotAvailable
        }

        do {
            let session = LanguageModelSession(instructions: systemInstructions)
            self.session = session

            let response = try await session.respond(
                to: trimmedText,
                generating: ParsedTaskList.self
            )

            let parsedList = response.content

            guard !parsedList.tasks.isEmpty else {
                throw TaskParsingError.noTasksFound
            }

            return parsedList.tasks
        } catch let error as TaskParsingError {
            throw error
        } catch {
            throw TaskParsingError.parsingFailed(error.localizedDescription)
        }
    }
}
