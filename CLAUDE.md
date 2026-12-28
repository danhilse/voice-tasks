# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build and Test Commands

```bash
# Build the project
xcodebuild -project "test tasks.xcodeproj" -scheme "test tasks" -destination 'platform=iOS Simulator,name=iPhone 17' build

# Run all tests
xcodebuild -project "test tasks.xcodeproj" -scheme "test tasks" -destination 'platform=iOS Simulator,name=iPhone 17' test

# Run a specific test
xcodebuild -project "test tasks.xcodeproj" -scheme "test tasks" -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:"test tasksTests/test_tasksTests/example" test
```

## Architecture

This is a SwiftUI iOS task manager app using Core Data for persistence.

- **App Entry Point**: `test_tasksApp.swift` - Injects the Core Data managed object context into the SwiftUI environment
- **Persistence Layer**: `Persistence.swift` - Singleton `PersistenceController` manages the `NSPersistentContainer`; includes an in-memory `preview` instance for SwiftUI previews
- **Data Model**: `test_tasks.xcdatamodeld` - Core Data model with a `Task` entity
- **UI**: `ContentView.swift` - Main view with task list, search, sort, and CRUD functionality

### Data Model

The `Task` entity has the following attributes:
- `title` (String) - Task name
- `isCompleted` (Boolean) - Completion status, default false
- `priority` (Integer 16) - 0=low, 1=medium, 2=high
- `createdAt` (Date) - When the task was created
- `dueDate` (Date, optional) - Optional due date

Note: Use `TaskEntity` typealias to avoid conflicts with Swift's `Task` concurrency type.

### UI Components

- **ContentView** - Main view with:
  - Search bar (pull down to reveal)
  - Sort menu (Priority, Due Date, A-Z, Created)
  - Sections: Active and Completed
  - Empty state when no tasks exist
  - Task count in navigation title

- **TaskRowView** - Individual task display:
  - Checkbox to toggle completion (with strikethrough)
  - Due date with overdue highlighting (red)
  - Priority indicator (colored circle: red/yellow/green)
  - Tap title to edit, tap circle to cycle priority

- **TaskFormSheet** - Add new task form
- **EditTaskSheet** - Edit existing task

- **HapticManager** - Centralized haptic feedback (light, medium, selection, success, warning)

### Interactions

- Swipe right: Complete/undo task
- Swipe left: Delete task
- Tap checkbox: Toggle completion
- Tap priority circle: Cycle through low/medium/high
- Tap task title: Open edit sheet

## Testing

- **Unit Tests**: Use Swift Testing framework (`import Testing`, `@Test` macro)
- **UI Tests**: Use XCTest framework with `XCUIApplication`
