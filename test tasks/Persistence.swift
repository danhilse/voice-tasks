//
//  Persistence.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import CoreData

struct PersistenceController {
    static let shared = PersistenceController()

    @MainActor
    static let preview: PersistenceController = {
        let result = PersistenceController(inMemory: true)
        let viewContext = result.container.viewContext

        let calendar = Calendar.current
        let today = Date()

        // (title, priority, isCompleted, daysFromToday for due date - nil means no due date)
        let sampleTasks: [(String, Int16, Bool, Int?)] = [
            ("Buy groceries", 2, false, -1),           // Overdue (yesterday)
            ("Call mom", 1, true, nil),                // Completed, no due date
            ("Read book", 0, false, 7),                // Due in a week
            ("Finish project report", 2, false, 0),    // Due today
            ("Schedule dentist appointment", 1, false, nil)  // No due date
        ]

        for (index, taskData) in sampleTasks.enumerated() {
            let newTask = TaskEntity(context: viewContext)
            newTask.title = taskData.0
            newTask.priority = taskData.1
            newTask.isCompleted = taskData.2
            newTask.createdAt = today.addingTimeInterval(TimeInterval(index * -3600))
            if let daysOffset = taskData.3 {
                newTask.dueDate = calendar.date(byAdding: .day, value: daysOffset, to: today)
            }
        }

        do {
            try viewContext.save()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
        return result
    }()

    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "test_tasks")
        if inMemory {
            container.persistentStoreDescriptions.first!.url = URL(fileURLWithPath: "/dev/null")
        }
        loadStores(recoveringIncompatibleStore: true)
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    /// Core Data error codes meaning the on-disk store was built from a model
    /// this build can't migrate from (e.g. the template `Item` entity that was
    /// replaced by `Task` without a versioned model).
    private static let incompatibleStoreCodes: Set<Int> = [
        NSPersistentStoreIncompatibleVersionHashError,  // 134100
        NSMigrationMissingSourceModelError,             // 134130
        NSMigrationMissingMappingModelError,            // 134140
        NSMigrationError,                               // 134110
    ]

    private func loadStores(recoveringIncompatibleStore: Bool) {
        var failedDescription: NSPersistentStoreDescription?
        var loadError: NSError?

        container.loadPersistentStores { storeDescription, error in
            if let error = error as NSError? {
                failedDescription = storeDescription
                loadError = error
            }
        }

        guard let error = loadError else { return }

        #if DEBUG
        // Development-only recovery: the schema changed without a migration path.
        // Destroy the stale store and start fresh rather than crashing on every launch.
        // Release builds still fail loudly so real user data is never silently wiped.
        if recoveringIncompatibleStore,
           error.domain == NSCocoaErrorDomain,
           Self.incompatibleStoreCodes.contains(error.code),
           let url = failedDescription?.url {
            print("⚠️ PersistenceController: store at \(url.path) is incompatible with the current model (code \(error.code)). Destroying and recreating it (DEBUG only).")
            do {
                try container.persistentStoreCoordinator.destroyPersistentStore(at: url, type: .sqlite)
            } catch {
                fatalError("Failed to destroy incompatible store: \(error)")
            }
            loadStores(recoveringIncompatibleStore: false)
            return
        }
        #endif

        fatalError("Unresolved error \(error), \(error.userInfo)")
    }
}
