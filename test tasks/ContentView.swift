//
//  ContentView.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import SwiftUI
import CoreData

typealias TaskEntity = test_tasks.Task

enum SortOption: String, CaseIterable {
    case priority = "Priority"
    case dueDate = "Due Date"
    case alphabetical = "A-Z"
    case created = "Created"
}

struct ContentView: View {
    @Environment(\.managedObjectContext) private var viewContext

    // Sorting happens in memory (see `sortedFilteredTasks`) because it depends on `sortOption`.
    @FetchRequest(sortDescriptors: [], animation: .default)
    private var tasks: FetchedResults<TaskEntity>

    @State private var showingAddSheet = false
    @State private var newTaskTitle = ""
    @State private var newTaskPriority: Int16 = 1
    @State private var newTaskDueDate: Date? = nil

    @State private var searchText = ""
    @State private var sortOption: SortOption = .priority
    @State private var taskToEdit: TaskEntity? = nil
    @State private var showingBulkInput = false

    private var incompleteTasks: Int {
        tasks.filter { !$0.isCompleted }.count
    }

    /// Filters by search text and sorts by the selected option. Computed once per
    /// list render and then partitioned, instead of once per section.
    private func sortedFilteredTasks() -> [TaskEntity] {
        let filtered = searchText.isEmpty
            ? Array(tasks)
            : tasks.filter { ($0.title ?? "").localizedCaseInsensitiveContains(searchText) }

        return filtered.sorted { t1, t2 in
            switch sortOption {
            case .priority:
                if t1.priority != t2.priority {
                    return t1.priority > t2.priority
                }
                return (t1.createdAt ?? .distantPast) < (t2.createdAt ?? .distantPast)
            case .dueDate:
                let d1 = t1.dueDate ?? Date.distantFuture
                let d2 = t2.dueDate ?? Date.distantFuture
                return d1 < d2
            case .alphabetical:
                return (t1.title ?? "").localizedStandardCompare(t2.title ?? "") == .orderedAscending
            case .created:
                return (t1.createdAt ?? .distantPast) < (t2.createdAt ?? .distantPast)
            }
        }
    }

    var body: some View {
        NavigationView {
            Group {
                if tasks.isEmpty {
                    emptyStateView
                } else {
                    taskListView
                }
            }
            .searchable(text: $searchText, prompt: "Search tasks")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    sortMenu
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 16) {
                        Button(action: {
                            HapticManager.light()
                            showingBulkInput = true
                        }) {
                            Label("AI Tasks", systemImage: "sparkles")
                        }
                        Button(action: {
                            HapticManager.light()
                            showingAddSheet = true
                        }) {
                            Label("Add Task", systemImage: "plus")
                        }
                    }
                }
            }
            .navigationTitle(tasks.isEmpty ? "Tasks" : "Tasks (\(incompleteTasks))")
        }
        .sheet(isPresented: $showingAddSheet) {
            TaskFormSheet(
                navigationTitle: "New Task",
                title: $newTaskTitle,
                priority: $newTaskPriority,
                dueDate: $newTaskDueDate,
                onSave: {
                    addTask(title: newTaskTitle, priority: newTaskPriority, dueDate: newTaskDueDate)
                    resetAddSheet()
                },
                onCancel: {
                    resetAddSheet()
                }
            )
        }
        .sheet(item: $taskToEdit) { task in
            EditTaskSheet(task: task) {
                taskToEdit = nil
            }
        }
        .sheet(isPresented: $showingBulkInput) {
            BulkTaskInputSheet()
        }
    }

    private var sortMenu: some View {
        Menu {
            ForEach(SortOption.allCases, id: \.self) { option in
                Button {
                    HapticManager.selection()
                    sortOption = option
                } label: {
                    HStack {
                        Text(option.rawValue)
                        if sortOption == option {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 64))
                .foregroundColor(.gray.opacity(0.5))
            Text("No Tasks")
                .font(.title2)
                .fontWeight(.medium)
            Text("Tap + to add your first task")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }

    private var taskListView: some View {
        let sorted = sortedFilteredTasks()
        let activeTasks = sorted.filter { !$0.isCompleted }
        let completedTasks = sorted.filter { $0.isCompleted }

        return List {
            if !activeTasks.isEmpty {
                Section("Active") {
                    ForEach(activeTasks) { task in
                        taskRow(for: task)
                    }
                }
            }

            if !completedTasks.isEmpty {
                Section("Completed") {
                    ForEach(completedTasks) { task in
                        taskRow(for: task)
                    }
                }
            }
        }
    }

    private func taskRow(for task: TaskEntity) -> some View {
        TaskRowView(task: task, onDelete: { deleteTask(task) }, onTap: {
            HapticManager.light()
            taskToEdit = task
        })
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                HapticManager.success()
                toggleCompletion(task)
            } label: {
                Label(task.isCompleted ? "Undo" : "Complete", systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(task.isCompleted ? .orange : .green)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                HapticManager.warning()
                deleteTask(task)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func resetAddSheet() {
        newTaskTitle = ""
        newTaskPriority = 1
        newTaskDueDate = nil
        showingAddSheet = false
    }

    private func addTask(title: String, priority: Int16, dueDate: Date?) {
        withAnimation {
            let newTask = TaskEntity(context: viewContext)
            newTask.title = title
            newTask.priority = priority
            newTask.isCompleted = false
            newTask.createdAt = Date()
            newTask.dueDate = dueDate

            do {
                try viewContext.save()
                HapticManager.success()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }

    private func toggleCompletion(_ task: TaskEntity) {
        withAnimation {
            task.isCompleted.toggle()
            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }

    private func deleteTask(_ task: TaskEntity) {
        withAnimation {
            viewContext.delete(task)
            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

// MARK: - Haptic Manager

struct HapticManager {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

// MARK: - Task Row View

struct TaskRowView: View {
    @ObservedObject var task: TaskEntity
    @Environment(\.managedObjectContext) private var viewContext
    var onDelete: () -> Void
    var onTap: () -> Void

    private var isOverdue: Bool {
        guard let dueDate = task.dueDate, !task.isCompleted else { return false }
        // Due dates are day-granular: a task due today isn't overdue until tomorrow.
        return dueDate < Calendar.current.startOfDay(for: Date())
    }

    var body: some View {
        HStack {
            Button(action: {
                HapticManager.light()
                toggleCompletion()
            }) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(task.isCompleted ? .green : .gray)
                    .font(.title2)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title ?? "Untitled")
                    .strikethrough(task.isCompleted)
                    .foregroundColor(task.isCompleted ? .secondary : .primary)

                if let dueDate = task.dueDate {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption2)
                        Text(dueDate, style: .date)
                            .font(.caption)
                    }
                    .foregroundColor(isOverdue ? .red : .secondary)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)

            Spacer()

            Button(action: {
                HapticManager.selection()
                cyclePriority()
            }) {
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

    private func cyclePriority() {
        withAnimation {
            task.priority = (task.priority + 1) % 3
            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }

    private func toggleCompletion() {
        withAnimation {
            task.isCompleted.toggle()
            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

// MARK: - Task Form Sheet

/// Shared add/edit form used by the add sheet, the edit sheet, and the
/// parsed-task edit sheet.
struct TaskFormSheet: View {
    let navigationTitle: String
    @Binding var title: String
    @Binding var priority: Int16
    @Binding var dueDate: Date?
    var onSave: () -> Void
    var onCancel: () -> Void

    /// The toggle is derived from `dueDate`, so there's no separate flag to keep in sync.
    private var hasDueDate: Binding<Bool> {
        Binding(
            get: { dueDate != nil },
            set: { isOn in
                dueDate = isOn ? (dueDate ?? Calendar.current.startOfDay(for: Date())) : nil
            }
        )
    }

    var body: some View {
        NavigationView {
            Form {
                Section("Task Details") {
                    TextField("Task title", text: $title)
                }

                Section("Priority") {
                    Picker("Priority", selection: $priority) {
                        Text("Low").tag(Int16(0))
                        Text("Medium").tag(Int16(1))
                        Text("High").tag(Int16(2))
                    }
                    .pickerStyle(.segmented)
                }

                Section("Due Date") {
                    Toggle("Set due date", isOn: hasDueDate)

                    if let current = dueDate {
                        DatePicker(
                            "Due date",
                            selection: Binding(
                                get: { current },
                                set: { dueDate = Calendar.current.startOfDay(for: $0) }
                            ),
                            displayedComponents: .date
                        )
                        .datePickerStyle(.graphical)
                    }
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: onSave)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

// MARK: - Edit Task Sheet

struct EditTaskSheet: View {
    @ObservedObject var task: TaskEntity
    @Environment(\.managedObjectContext) private var viewContext
    var onDismiss: () -> Void

    @State private var editedTitle: String
    @State private var editedPriority: Int16
    @State private var editedDueDate: Date?

    init(task: TaskEntity, onDismiss: @escaping () -> Void) {
        self.task = task
        self.onDismiss = onDismiss
        _editedTitle = State(initialValue: task.title ?? "")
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
            onCancel: onDismiss
        )
    }

    private func saveChanges() {
        task.title = editedTitle
        task.priority = editedPriority
        task.dueDate = editedDueDate

        do {
            try viewContext.save()
            HapticManager.success()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }

        onDismiss()
    }
}

#Preview {
    ContentView().environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
