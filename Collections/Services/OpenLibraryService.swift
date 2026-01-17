//
//  OpenLibraryService.swift
//  Collections
//
//  Created by Dave Paola on 1/17/26.
//

import Foundation

enum OpenLibraryError: Error {
    case bookNotFound
    case invalidISBN
    case networkError(Error)
    case decodingError(Error)
}

struct BookMetadata: Codable, Sendable {
    let title: String
    let authors: [AuthorReference]?
    let publishers: [String]?
    let publishDate: String?
    let numberOfPages: Int?
    let covers: [Int]?
    let isbn10: [String]?
    let isbn13: [String]?

    enum CodingKeys: String, CodingKey {
        case title
        case authors
        case publishers
        case publishDate = "publish_date"
        case numberOfPages = "number_of_pages"
        case covers
        case isbn10 = "isbn_10"
        case isbn13 = "isbn_13"
    }
}

struct AuthorReference: Codable, Sendable {
    let key: String
}

struct AuthorDetails: Codable, Sendable {
    let name: String
}

actor OpenLibraryService {
    private let session: URLSession
    private let baseURL = "https://openlibrary.org"
    private let coversBaseURL = "https://covers.openlibrary.org"

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchBook(isbn: String) async throws -> BookMetadata {
        let sanitizedISBN = isbn.replacingOccurrences(of: "-", with: "")

        guard isValidISBN(sanitizedISBN) else {
            throw OpenLibraryError.invalidISBN
        }

        let url = URL(string: "\(baseURL)/isbn/\(sanitizedISBN).json")!

        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(from: url)
        } catch {
            throw OpenLibraryError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw OpenLibraryError.networkError(URLError(.badServerResponse))
        }

        if httpResponse.statusCode == 404 {
            throw OpenLibraryError.bookNotFound
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw OpenLibraryError.networkError(URLError(.badServerResponse))
        }

        do {
            let decoder = JSONDecoder()
            return try decoder.decode(BookMetadata.self, from: data)
        } catch {
            throw OpenLibraryError.decodingError(error)
        }
    }

    func fetchAuthorName(key: String) async throws -> String {
        let url = URL(string: "\(baseURL)\(key).json")!

        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(from: url)
        } catch {
            throw OpenLibraryError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw OpenLibraryError.networkError(URLError(.badServerResponse))
        }

        do {
            let decoder = JSONDecoder()
            let author = try decoder.decode(AuthorDetails.self, from: data)
            return author.name
        } catch {
            throw OpenLibraryError.decodingError(error)
        }
    }

    func coverImageURL(isbn: String, size: CoverSize = .large) -> URL? {
        let sanitizedISBN = isbn.replacingOccurrences(of: "-", with: "")
        guard isValidISBN(sanitizedISBN) else { return nil }
        return URL(string: "\(coversBaseURL)/b/isbn/\(sanitizedISBN)-\(size.rawValue).jpg")
    }

    private func isValidISBN(_ isbn: String) -> Bool {
        let digits = isbn.filter { $0.isNumber || $0 == "X" }
        return digits.count == 10 || digits.count == 13
    }
}

enum CoverSize: String {
    case small = "S"
    case medium = "M"
    case large = "L"
}
