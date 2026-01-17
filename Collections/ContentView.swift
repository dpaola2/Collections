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
    @State private var searchText = ""

    private var filteredBooks: [Book] {
        if searchText.isEmpty {
            return books
        }
        return books.filter { book in
            book.title.localizedCaseInsensitiveContains(searchText) ||
            book.author.localizedCaseInsensitiveContains(searchText)
        }
    }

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
                        ForEach(filteredBooks) { book in
                            NavigationLink(destination: BookDetailView(book: book)) {
                                BookRowView(book: book)
                            }
                        }
                        .onDelete(perform: deleteBooks)
                    }
                    .searchable(text: $searchText, prompt: "Search by title or author")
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
        HStack(spacing: 12) {
            if let coverData = book.coverImage, let uiImage = UIImage(data: coverData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 50, height: 70)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.2))
                    .frame(width: 50, height: 70)
                    .overlay {
                        Image(systemName: "book.closed")
                            .foregroundColor(.secondary)
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(book.title)
                    .font(.headline)
                    .lineLimit(2)
                Text(book.author)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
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
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var coverImageData: Data?

    private let openLibraryService = OpenLibraryService()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(isbn)
                        .font(.headline)
                } header: {
                    Text("Scanned ISBN")
                }

                if isLoading {
                    Section {
                        HStack {
                            Spacer()
                            ProgressView("Looking up book...")
                            Spacer()
                        }
                    }
                } else {
                    if let errorMessage {
                        Section {
                            Text(errorMessage)
                                .foregroundColor(.secondary)
                                .font(.subheadline)
                        }
                    }

                    if let coverImageData, let uiImage = UIImage(data: coverImageData) {
                        Section {
                            HStack {
                                Spacer()
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(maxHeight: 200)
                                    .cornerRadius(8)
                                    .shadow(radius: 4)
                                Spacer()
                            }
                        } header: {
                            Text("Cover")
                        }
                    }

                    Section {
                        TextField("Title", text: $title)
                        TextField("Author", text: $author)
                        TextField("Genre (optional)", text: $genre)
                    } header: {
                        Text("Book Details")
                    }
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
                    .disabled(title.isEmpty || author.isEmpty || isLoading)
                }
            }
            .task {
                await fetchBookMetadata()
            }
        }
    }

    private func fetchBookMetadata() async {
        do {
            let metadata = try await openLibraryService.fetchBook(isbn: isbn)
            title = metadata.title

            if let authorRef = metadata.authors?.first {
                let authorName = try await openLibraryService.fetchAuthorName(key: authorRef.key)
                author = authorName
            }

            if let coverURL = openLibraryService.coverImageURL(isbn: isbn) {
                let (data, _) = try await URLSession.shared.data(from: coverURL)
                coverImageData = data
            }

            isLoading = false
        } catch let error as OpenLibraryError {
            isLoading = false
            switch error {
            case .bookNotFound:
                errorMessage = "Book not found. Please enter details manually."
            case .invalidISBN:
                errorMessage = "Invalid ISBN. Please enter details manually."
            case .networkError:
                errorMessage = "Network error. Please enter details manually."
            case .decodingError:
                errorMessage = "Could not parse book data. Please enter details manually."
            }
        } catch {
            isLoading = false
            errorMessage = "An error occurred. Please enter details manually."
        }
    }

    private func saveBook() {
        let book = Book(
            title: title,
            author: author,
            isbn: isbn,
            genre: genre.isEmpty ? nil : genre,
            coverImage: coverImageData
        )
        modelContext.insert(book)
        isPresented = false
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Book.self, inMemory: true)
}
