import Foundation
import Testing
@testable import WidgetFactoryCore

/// Answers every request with a canned result and remembers the last request it saw.
private final class StubHTTPClient: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private let result: Result<(Data, URLResponse), any Error>
    private var requests: [URLRequest] = []

    init(status: Int, body: String) {
        let response = HTTPURLResponse(
            url: URL(string: "https://example.test")!, statusCode: status, httpVersion: nil, headerFields: nil)!
        result = .success((Data(body.utf8), response))
    }

    init(response: URLResponse, body: String = "") {
        result = .success((Data(body.utf8), response))
    }

    init(error: any Error) {
        result = .failure(error)
    }

    var lastRequest: URLRequest? {
        lock.withLock { requests.last }
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        lock.withLock { requests.append(request) }
        return try result.get()
    }
}

@Suite("Sample task API")
struct TodoAPITests {
    private let base = URL(string: "https://example.test")!

    private let page = """
        {"todos":[
          {"id":1,"todo":"Do something nice for someone you care about","completed":false,"userId":152},
          {"id":2,"todo":"Memorize a poem","completed":true,"userId":13}
        ],"total":254,"skip":0,"limit":2}
        """

    @Test("A successful response is decoded")
    func decodes() async throws {
        let api = TodoAPI(baseURL: base, client: StubHTTPClient(status: 200, body: page))
        let todos = try await api.fetchTodos(limit: 2)
        #expect(todos == [
            RemoteTodo(id: 1, todo: "Do something nice for someone you care about", completed: false, userId: 152),
            RemoteTodo(id: 2, todo: "Memorize a poem", completed: true, userId: 13),
        ])
    }

    @Test("The request asks the todos endpoint for the given number of tasks")
    func buildsRequest() async throws {
        let client = StubHTTPClient(status: 200, body: page)
        _ = try await TodoAPI(baseURL: base, client: client).fetchTodos(limit: 7)
        #expect(client.lastRequest?.url?.absoluteString == "https://example.test/todos?limit=7")
    }

    @Test("An error status is reported with its code", arguments: [199, 300, 404, 500])
    func badStatus(code: Int) async {
        let api = TodoAPI(baseURL: base, client: StubHTTPClient(status: code, body: page))
        await #expect(throws: APIError.badStatus(code)) {
            try await api.fetchTodos()
        }
    }

    @Test("A body that is not the expected JSON is a decoding error", arguments: ["", "<html>", "{\"items\":[]}", "[]"])
    func malformedBody(body: String) async {
        let api = TodoAPI(baseURL: base, client: StubHTTPClient(status: 200, body: body))
        await #expect(throws: APIError.decoding) {
            try await api.fetchTodos()
        }
    }

    @Test("A failed connection is a transport error")
    func transportFailure() async {
        let api = TodoAPI(baseURL: base, client: StubHTTPClient(error: URLError(.notConnectedToInternet)))
        await #expect(throws: APIError.transport) {
            try await api.fetchTodos()
        }
    }

    @Test("A response that is not HTTP is a transport error")
    func nonHTTPResponse() async {
        let response = URLResponse(url: base, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)
        let api = TodoAPI(baseURL: base, client: StubHTTPClient(response: response))
        await #expect(throws: APIError.transport) {
            try await api.fetchTodos()
        }
    }

    @Test("Every error has a message a person can read")
    func messages() {
        for error in [APIError.transport, .badStatus(503), .decoding] {
            #expect(error.errorDescription?.isEmpty == false)
        }
        #expect(APIError.badStatus(503).errorDescription?.contains("503") == true)
    }
}
