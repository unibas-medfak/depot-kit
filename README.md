# DepotKit

A Swift client for [Depot](https://github.com/unibas-medfak/depot/), a file storage backend. DepotKit provides async/await APIs for listing, uploading, downloading, and deleting files.

Built with [swift-dependencies](https://github.com/pointfreeco/swift-dependencies) for easy dependency injection and testability.

## Installation

Add DepotKit to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/unibas-medfak/depot-kit", from: "1.0.0"),
]
```

Then add it to your target:

```swift
.target(
    name: "MyApp",
    dependencies: [
        .product(name: "DepotKit", package: "depot-kit"),
    ]
)
```

## Requirements

- iOS 15+ / macOS 12+ / tvOS 15+ / watchOS 8+
- Swift 6.2+

## Usage

Access DepotKit through the `@Dependency` property wrapper:

```swift
import Dependencies
import DepotKit

@Dependency(DepotKit.self) var depotKit
```

### List files

```swift
let entries = try await depotKit.list(
    atHost: "depot.example.com",
    withToken: "your-jwt-token",
    path: "/"
)

for entry in entries {
    print("\(entry.name) (\(entry.type)) - \(entry.size) bytes")
}
```

Returns `[DepotListResponse]` where each entry contains:

| Property   | Type       | Description                    |
|------------|------------|--------------------------------|
| `name`     | `String`   | File or folder name            |
| `type`     | `FileType` | `.file` or `.folder`           |
| `size`     | `Int`      | Size in bytes                  |
| `modified` | `Date`     | Last modification timestamp    |

### Upload a file

```swift
let data = Data("Hello, Depot!".utf8)
let response = try await depotKit.upload(
    toHost: "depot.example.com",
    withToken: "your-jwt-token",
    file: data,
    asFileName: "docs/hello.txt"
)

print("Uploaded \(response.bytes) bytes (sha256: \(response.sha256))")
```

The `asFileName` parameter supports paths with directories (e.g. `"folder/file.txt"`), which will upload the file into the specified subdirectory.

Returns `DepotUploadResponse` with `bytes` and `sha256`.

### Download a file

```swift
let localURL = URL(fileURLWithPath: "/tmp/hello.txt")
try await depotKit.download(
    fromHost: "depot.example.com",
    withToken: "your-jwt-token",
    fileName: "docs/hello.txt",
    toLocalURL: localURL
)
```

### Delete a file or folder

```swift
// Delete a single file
try await depotKit.delete(
    fromHost: "depot.example.com",
    withToken: "your-jwt-token",
    fileName: "docs/hello.txt"
)

// Delete a folder recursively
try await depotKit.delete(
    fromHost: "depot.example.com",
    withToken: "your-jwt-token",
    fileName: "docs"
)
```

## Error handling

All methods throw `DepotError` for HTTP failures:

```swift
public enum DepotError: Error, Equatable {
    case unauthorized                              // 401 / 403
    case notFound                                  // 404
    case serverError(statusCode: Int, body: String) // other non-2xx
}
```

## Testing

DepotKit uses `@DependencyClient`, so you can override any method in tests:

```swift
@Test(
    .dependencies {
        $0[DepotKit.self].list = { _, _, _ in
            [DepotListResponse(name: "mock.txt", type: .file, size: 10, modified: Date())]
        }
    }
)
func example() async throws {
    @Dependency(DepotKit.self) var depotKit
    let results = try await depotKit.list(atHost: "", withToken: "", path: "/")
    #expect(results.count == 1)
}
```

## License

See [LICENSE](LICENSE) for details.
