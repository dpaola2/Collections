//
//  CollectionsApp.swift
//  Collections
//
//  Created by Dave Paola on 1/17/26.
//

import SwiftData
import SwiftUI

@main
struct CollectionsApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Book.self)
    }
}
