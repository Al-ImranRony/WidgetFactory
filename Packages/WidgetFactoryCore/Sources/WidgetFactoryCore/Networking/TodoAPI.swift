import Foundation

/// The one thing the networking layer needs from the outside world, so tests can replace it.
public protocol HTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }
}

/// A sample task as the demo API returns it.
public struct RemoteTodo: Codable, Identifiable, Equatable, Sendable {
    public let id: Int
    public let todo: String
    public let completed: Bool
    public let userId: Int

    public init(id: Int, todo: String, completed: Bool, userId: Int) {
        self.id = id
        self.todo = todo
        self.completed = completed
        self.userId = userId
    }
}

struct RemoteTodoPage: Decodable {
    let todos: [RemoteTodo]
}

public enum APIError: Error, Equatable, Sendable, LocalizedError {
    /// The request never produced an HTTP response: no connection, time-out, cancelled.
    case transport
    /// The server answered with a status outside 200–299.
    case badStatus(Int)
    /// The response body was not the JSON this client expects.
    case decoding

    public var errorDescription: String? {
        switch self {
        case .transport: "Could not reach the server. Check your connection and try again."
        case .badStatus(let code): "The server returned an error (\(code))."
        case .decoding: "The server sent a response this version of the app does not understand."
        }
    }
}

/// Fetches sample tasks from dummyjson.com, the demo API the first version of this app read from.
public struct TodoAPI: Sendable {
    public static let defaultBaseURL = URL(string: "https://dummyjson.com")!

    private let baseURL: URL
    private let client: any HTTPClient

    public init(baseURL: URL = TodoAPI.defaultBaseURL, client: any HTTPClient = URLSessionHTTPClient()) {
        self.baseURL = baseURL
        self.client = client
    }

    public func fetchTodos(limit: Int = 12) async throws(APIError) -> [RemoteTodo] {
        var request = URLRequest(url: baseURL.appending(path: "todos").appending(queryItems: [
            URLQueryItem(name: "limit", value: String(limit)),
        ]))
        request.timeoutInterval = 15

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await client.data(for: request)
        } catch {
            throw .transport
        }

        guard let http = response as? HTTPURLResponse else { throw .transport }
        guard (200..<300).contains(http.statusCode) else { throw .badStatus(http.statusCode) }

        do {
            return try JSONDecoder().decode(RemoteTodoPage.self, from: data).todos
        } catch {
            throw .decoding
        }
    }
}
