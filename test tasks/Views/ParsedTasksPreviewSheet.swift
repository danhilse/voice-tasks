//
//  ParsedTasksPreviewSheet.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import SwiftUI
import CoreData

/// Editable version of a parsed task for the preview sheet
struct EditableTask: Identifiable {
    let id = UUID()
    var title: String
    var priority: Int16
    var dueDate: Date?

    init(from parsedTask: ParsedTask, dateResolver: RelativeDateResolver = RelativeDateResolver()) {
        self.title = parsedTask.title
        self.priority = parsedTask.priority.toInt16
        self.dueDate = dateResolver.resolve(parsedTask.dueDate)
    }
}

struct ParsedTasksPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.managedObjectContext) private var viewContext

    let parsedTasks: [ParsedTask]
    let onComplete: () -> Void

    @State private var editableTasks: [EditableTask]
    @State private var taskToEdit: EditableTask?

    init(parsedTasks: [ParsedTask], onComplete: @escaping () -> Void) {
        self.parsedTasks = parsedTasks
        self.onComplete = onComplete
        // Seed once at creation. (An .onAppear on the Group re-fired whenever its
        // child switched to the empty state, restoring deleted tasks.)
        let resolver = RelativeDateResolver()
        _editableTasks = State(initialValue: parsedTasks.map { EditableTask(from: $0, dateResolver: resolver) })
    }

    var body: some View {
        NavigationView {
            Group {
                if editableTasks.isEmpty {
                    emptyState
                } else {
                    taskList
                }
            }
            .navigationTitle("Review Tasks (\(editableTasks.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create All") {
                        createAllTasks()
                    }
                    .disabled(editableTasks.isEmpty)
                }
            }
            .sheet(item: $taskToEdit) { task in
                EditParsedTaskSheet(task: task) { updatedTask in
                    if let index = editableTasks.firstIndex(where: { $0.id == updatedTask.id }) {
                        editableTasks[index] = updatedTask
                    }
                    taskToEdit = nil
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray")
                .font(.system(size: 48))
                .foregroundColor(.gray.opacity(0.5))
            Text("No tasks to create")
                .font(.headline)
                .foregroundColor(.secondary)
        }
    }

    private var taskList: some View {
        List {
            Section {
                ForEach(editableTasks) { task in
                    PreviewTaskRow(task: task) {
                        HapticManager.light()
                        taskToEdit = task
                    } onCyclePriority: {
                        cyclePriority(for: task)
                    }
                }
                .onDelete(perform: deleteTasks)
            } footer: {
                Text("Tap a task to edit, swipe to delete")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func cyclePriority(for task: EditableTask) {
        if let index = editableTasks.firstIndex(where: { $0.id == task.id }) {
            HapticManager.selection()
            editableTasks[index].priority = (editableTasks[index].priority + 1) % 3
        }
    }

    private func deleteTasks(at offsets: IndexSet) {
        HapticManager.warning()
        editableTasks.remove(atOffsets: offsets)
    }

    private func createAllTasks() {
        for task in editableTasks {
            let newTask = TaskEntity(context: viewContext)
            newTask.title = task.title
            newTask.priority = task.priority
            newTask.isCompleted = false
            newTask.createdAt = Date()
            newTask.dueDate = task.dueDate
        }

        do {
            try viewContext.save()
            HapticManager.success()
            dismiss()
            onComplete()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
}

// MARK: - Preview Task Row

struct PreviewTaskRow: View {
    let task: EditableTask
    let onTap: () -> Void
    let onCyclePriority: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)

                if let dueDate = task.dueDate {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption2)
                        Text(dueDate, style: .date)
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)

            Spacer()

            Button(action: onCyclePriority) {
                Circle()
                    .fill(priorityColor)
                    .frame(width: 12, height: 12)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    private var priorityColor: Color {
        switch task.priority {
        case 2: return .red
        case 1: return .yellow
        default: return .green
        }
    }
}

// MARK: - Edit Parsed Task Sheet

struct EditParsedTaskSheet: View {
    @Environment(\.dismiss) private var dismiss

    let task: EditableTask
    let onSave: (EditableTask) -> Void

    @State private var editedTitle: String
    @State private var editedPriority: Int16
    @State private var editedDueDate: Date?

    init(task: EditableTask, onSave: @escaping (EditableTask) -> Void) {
        self.task = task
        self.onSave = onSave
        _editedTitle = State(initialValue: task.title)
        _editedPriority = State(initialValue: task.priority)
        _editedDueDate = State(initialValue: task.dueDate)
    }

    var body: some View {
        TaskFormSheet(
            navigationTitle: "Edit Task",
            title: $editedTitle,
            priority: $editedPriority,
            dueDate: $editedDueDate,
            onSave: saveChanges,
            onCancel: { dismiss() }
        )
    }

    private func saveChanges() {
        var updatedTask = task
        updatedTask.title = editedTitle
        updatedTask.priority = editedPriority
        updatedTask.dueDate = editedDueDate
        onSave(updatedTask)
        dismiss()
    }
}

#Preview {
    let sampleTasks = [
        ParsedTask(title: "Buy groceries", priority: .medium, dueDate: ParsedDueDate(type: .relative, value: "tomorrow")),
        ParsedTask(title: "Urgent meeting", priority: .high, dueDate: ParsedDueDate(type: .relative, value: "monday")),
        ParsedTask(title: "Call dentist", priority: .low, dueDate: nil)
    ]

    return ParsedTasksPreviewSheet(parsedTasks: sampleTasks, onComplete: {})
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
