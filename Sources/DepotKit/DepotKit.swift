import Dependencies
import DependenciesMacros
import Foundation

@DependencyClient
public struct DepotKit: Sendable {
    public var list: @Sendable (_ atHost: String, _ withToken: String, _ path: String) async throws -> [DepotListResponse]
    public var upload: @Sendable (_ toHost: String, _ withToken: String, _ file: Data, _ asFileName: String, _ hash: Bool) async throws -> DepotUploadResponse
    public var download: @Sendable (_ fromHost: String, _ withToken: String, _ fileName: String, _ toLocalURL: URL) async throws -> Void
    public var delete: @Sendable (_ fromHost: String, _ withToken: String, _ fileName: String) async throws -> Void
}

public enum DepotError: Error, Equatable {
    case unauthorized
    case notFound
    case serverError(statusCode: Int, body: String)
}

extension DepotKit: DependencyKey {
    public static var liveValue: DepotKit {
        return DepotKit(
            list: { atHost, withToken, path in
                var components = URLComponents(string: "https://\(atHost)/list")!
                components.queryItems = [URLQueryItem(name: "path", value: path)]
                var request = URLRequest(url: components.url!)
                request.httpMethod = "GET"
                request.setValue("Bearer \(withToken)", forHTTPHeaderField: "Authorization")
                let (data, response) = try await URLSession.shared.data(for: request)
                try validateResponse(response, data: data)
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601WithFractionalSeconds
                return try decoder.decode([DepotListResponse].self, from: data)
            },
            upload: { toHost, withToken, file, asFileName, hash in
                let directory: String
                let fileName: String
                if let lastSlash = asFileName.lastIndex(of: "/") {
                    directory = "/" + asFileName[..<lastSlash]
                    fileName = String(asFileName[asFileName.index(after: lastSlash)...])
                }
                else {
                    directory = "/"
                    fileName = asFileName
                }

                var components = URLComponents(string: "https://\(toHost)/put")!
                var queryItems = [URLQueryItem(name: "path", value: directory)]
                if hash {
                    queryItems.append(URLQueryItem(name: "hash", value: "true"))
                }
                components.queryItems = queryItems
                var request = URLRequest(url: components.url!)
                request.httpMethod = "POST"
                request.setValue("Bearer \(withToken)", forHTTPHeaderField: "Authorization")

                let boundary = UUID().uuidString
                request.setValue(
                    "multipart/form-data; boundary=\(boundary)",
                    forHTTPHeaderField: "Content-Type"
                )

                var body = Data()
                body.append("--\(boundary)\r\n".data(using: .utf8)!)
                body.append(
                    "Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n"
                        .data(using: .utf8)!
                )
                body.append("Content-Type: application/octet-stream\r\n\r\n".data(using: .utf8)!)
                body.append(file)
                body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

                request.httpBody = body

                let (data, response) = try await URLSession.shared.data(for: request)
                try validateResponse(response, data: data)
                return try JSONDecoder().decode(DepotUploadResponse.self, from: data)
            },
            download: { fromHost, withToken, fileName, toLocalURL in
                var components = URLComponents(string: "https://\(fromHost)/get")!
                components.queryItems = [URLQueryItem(name: "file", value: fileName)]
                var request = URLRequest(url: components.url!)
                request.httpMethod = "GET"
                request.setValue("Bearer \(withToken)", forHTTPHeaderField: "Authorization")
                request.setValue("application/octet-stream", forHTTPHeaderField: "Accept")
                let (tempURL, response) = try await URLSession.shared.download(for: request)
                try validateResponse(response)
                try FileManager.default.moveItem(at: tempURL, to: toLocalURL)
            },
            delete: { fromHost, withToken, fileName in
                var components = URLComponents(string: "https://\(fromHost)/delete")!
                components.queryItems = [URLQueryItem(name: "path", value: fileName)]
                var request = URLRequest(url: components.url!)
                request.httpMethod = "GET"
                request.setValue("Bearer \(withToken)", forHTTPHeaderField: "Authorization")
                let (data, response) = try await URLSession.shared.data(for: request)
                try validateResponse(response, data: data)
            }
        )
    }
}

private func validateResponse(_ response: URLResponse, data: Data? = nil) throws {
    guard let httpResponse = response as? HTTPURLResponse else {
        throw URLError(.badServerResponse)
    }
    switch httpResponse.statusCode {
    case 200...299:
        return
    case 401, 403:
        throw DepotError.unauthorized
    case 404:
        throw DepotError.notFound
    default:
        let body = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        throw DepotError.serverError(statusCode: httpResponse.statusCode, body: body)
    }
}

extension JSONDecoder.DateDecodingStrategy {
    static var iso8601WithFractionalSeconds: Self {
        .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            guard let date = formatter.date(from: string) else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Expected ISO 8601 date with fractional seconds, got \(string)"
                )
            }
            return date
        }
    }
}

public struct DepotListResponse: Sendable, Decodable, Equatable {
    public let name: String
    public let type: FileType
    public let size: Int
    public let modified: Date

    public enum FileType: String, Sendable, Decodable, Equatable {
        case file = "FILE"
        case folder = "FOLDER"
    }
}

public struct DepotUploadResponse: Sendable, Decodable, Equatable {
    public let bytes: Int
    public let hash: String
}
