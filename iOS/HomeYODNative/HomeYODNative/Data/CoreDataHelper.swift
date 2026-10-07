//
//  CoreDataHelper.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 14/9/26.
//

import CoreData

class CoreDataHelper {
    static let shared = CoreDataHelper()
    
    lazy var persistentContainer: NSPersistentContainer = {
        let container = NSPersistentContainer(name: "HomeYOD")
        container.loadPersistentStores { _, error in
            if let error = error {
                fatalError("Unresolved error \(error)")
            }
        }
        return container
    }()
    
    var context: NSManagedObjectContext {
        return persistentContainer.viewContext
    }
    
    func saveContext() {
        if context.hasChanges {
            do {
                try context.save()
            } catch {
                print("Error saving context: \(error)")
            }
        }
    }
    
    func delete(_ item: MediaItem) {
        context.delete(item)
    }
}
