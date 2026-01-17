//
//  BookDetailView.swift
//  Collections
//
//  Created by Dave Paola on 1/17/26.
//

import SwiftUI
import SwiftData

struct BookDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var book: Book

    @State private var isEditing = false
    @State private var showDeleteConfirmation = false

    @State private var editedTitle: String = ""
    @State private var editedAuthor: String = ""
    @State private var editedGenre: String = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                coverImageView

                if isEditing {
                    editingForm
                } else {
                    bookInfoView
                }
            }
            .padding()
        }
        .navigationTitle(isEditing ? "Edit Book" : book.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if isEditing {
                    Button("Done") {
                        saveChanges()
                    }
                    .disabled(editedTitle.isEmpty || editedAuthor.isEmpty)
                } else {
                    Button("Edit") {
                        startEditing()
                    }
                }
            }

            if isEditing {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        cancelEditing()
                    }
                }
            }
        }
        .confirmationDialog(
            "Delete Book",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                deleteBook()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete \"\(book.title)\"? This action cannot be undone.")
        }
    }

    @ViewBuilder
    private var coverImageView: some View {
        if let imageData = book.coverImage,
           let uiImage = UIImage(data: imageData) {
            Image(uiImage: uiImage)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxHeight: 300)
                .cornerRadius(8)
                .shadow(radius: 4)
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.2))
                .frame(width: 200, height: 300)
                .overlay {
                    Image(systemName: "book.closed")
                        .font(.system(size: 60))
                        .foregroundColor(.secondary)
                }
        }
    }

    @ViewBuilder
    private var bookInfoView: some View {
        VStack(spacing: 16) {
            VStack(spacing: 4) {
                Text(book.title)
                    .font(.title2)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text(book.author)
                    .font(.title3)
                    .foregroundColor(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                if let genre = book.genre, !genre.isEmpty {
                    DetailRow(label: "Genre", value: genre)
                }

                if let isbn = book.isbn {
                    DetailRow(label: "ISBN", value: isbn)
                }

                DetailRow(label: "Added", value: book.dateAdded.formatted(date: .long, time: .omitted))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 20)

            Button(role: .destructive) {
                showDeleteConfirmation = true
            } label: {
                Label("Delete Book", systemImage: "trash")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    private var editingForm: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Title")
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextField("Title", text: $editedTitle)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Author")
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextField("Author", text: $editedAuthor)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Genre")
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextField("Genre (optional)", text: $editedGenre)
                    .textFieldStyle(.roundedBorder)
            }
        }
    }

    private func startEditing() {
        editedTitle = book.title
        editedAuthor = book.author
        editedGenre = book.genre ?? ""
        isEditing = true
    }

    private func cancelEditing() {
        isEditing = false
    }

    private func saveChanges() {
        book.title = editedTitle
        book.author = editedAuthor
        book.genre = editedGenre.isEmpty ? nil : editedGenre
        isEditing = false
    }

    private func deleteBook() {
        modelContext.delete(book)
        dismiss()
    }
}

struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
        }
    }
}

#Preview {
    NavigationStack {
        BookDetailView(book: Book(
            title: "Fantastic Mr. Fox",
            author: "Roald Dahl",
            isbn: "9780140328721",
            genre: "Children's Fiction"
        ))
    }
    .modelContainer(for: Book.self, inMemory: true)
}
