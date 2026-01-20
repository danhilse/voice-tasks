//
//  test_tasksApp.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import SwiftUI
import CoreData

@main
struct test_tasksApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
