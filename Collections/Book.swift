//
//  Book.swift
//  Collections
//
//  Created by Dave Paola on 1/17/26.
//

import Foundation
import SwiftData

@Model
final class Book {
    var title: String
    var author: String
    var isbn: String?
    var genre: String?
    var coverImage: Data?
    var dateAdded: Date

    init(title: String, author: String, isbn: String? = nil, genre: String? = nil, coverImage: Data? = nil, dateAdded: Date = Date()) {
        self.title = title
        self.author = author
        self.isbn = isbn
        self.genre = genre
        self.coverImage = coverImage
        self.dateAdded = dateAdded
    }
}
