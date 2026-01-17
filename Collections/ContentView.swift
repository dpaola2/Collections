//
//  ContentView.swift
//  Collections
//
//  Created by Dave Paola on 1/17/26.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Book.dateAdded, order: .reverse) private var books: [Book]

    @State private var showScanner = false
    @State private var scannedISBN: String?
    @State private var showAddBook = false

    var body: some View {
        NavigationStack {
            Group {
                if books.isEmpty {
                    ContentUnavailableView {
                        Label("No Books", systemImage: "book.closed")
                    } description: {
                        Text("Scan an ISBN barcode to add your first book.")
                    } actions: {
                        Button("Scan Barcode") {
                            showScanner = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(books) { book in
                            BookRowView(book: book)
                        }
                        .onDelete(perform: deleteBooks)
                    }
                }
            }
            .navigationTitle("My Books")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showScanner = true
                    } label: {
                        Label("Scan ISBN", systemImage: "barcode.viewfinder")
                    }
                }
            }
            .sheet(isPresented: $showScanner) {
                ISBNScannerView(scannedISBN: $scannedISBN, isPresented: $showScanner)
            }
            .sheet(isPresented: $showAddBook) {
                if let isbn = scannedISBN {
                    AddBookView(isPresented: $showAddBook, isbn: isbn)
                }
            }
            .onChange(of: scannedISBN) { oldValue, newValue in
                if newValue != nil {
                    showAddBook = true
                }
            }
        }
    }

    private func deleteBooks(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(books[index])
        }
    }
}

struct BookRowView: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(book.title)
                .font(.headline)
            Text(book.author)
                .font(.subheadline)
                .foregroundColor(.secondary)
            if let isbn = book.isbn {
                Text("ISBN: \(isbn)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct AddBookView: View {
    @Environment(\.modelContext) private var modelContext
    @Binding var isPresented: Bool

    let isbn: String
    @State private var title = ""
    @State private var author = ""
    @State private var genre = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(isbn)
                        .font(.headline)
                } header: {
                    Text("Scanned ISBN")
                }

                Section {
                    TextField("Title", text: $title)
                    TextField("Author", text: $author)
                    TextField("Genre (optional)", text: $genre)
                } header: {
                    Text("Book Details")
                }
            }
            .navigationTitle("Add Book")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isPresented = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveBook()
                    }
                    .disabled(title.isEmpty || author.isEmpty)
                }
            }
        }
    }

    private func saveBook() {
        let book = Book(
            title: title,
            author: author,
            isbn: isbn,
            genre: genre.isEmpty ? nil : genre
        )
        modelContext.insert(book)
        isPresented = false
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Book.self, inMemory: true)
}
