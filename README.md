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

- iOS 17+ / macOS 14+ / tvOS 17+ / watchOS 10+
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
    path: "/",
    hash: true
)

for entry in entries {
    print("\(entry.name) (\(entry.type)) - \(entry.size) bytes, hash: \(entry.hash)")
}
```

Returns `[DepotListResponse]` where each entry contains:

| Property   | Type       | Description                                    |
|------------|------------|------------------------------------------------|
| `name`     | `String`   | File or folder name                            |
| `type`     | `FileType` | `.file` or `.folder`                           |
| `size`     | `Int`      | Size in bytes                                  |
| `modified` | `Date`     | Last modification timestamp                    |
| `hash`     | `String`   | MurmurHash3 (x64, 128-bit) hex digest          |

Pass `hash: false` to skip hash computation on the server.

### Upload a file

```swift
let data = Data("Hello, Depot!".utf8)
let response = try await depotKit.upload(
    toHost: "depot.example.com",
    withToken: "your-jwt-token",
    file: data,
    asFileName: "hello.txt",
    toPath: "/docs",
    hash: true
)

print("Uploaded \(response.bytes) bytes (hash: \(response.hash))")
```

| Parameter    | Description                                              |
|--------------|----------------------------------------------------------|
| `asFileName` | The name to store the file as                            |
| `toPath`     | Remote directory to upload into (defaults to `"/"` if empty) |
| `hash`       | Request a MurmurHash3 (x64, 128-bit) hash in the response |

Returns `DepotUploadResponse` with `bytes` and `hash`.

### Hashes

Both `list` and `upload` return MurmurHash3 (x64, 128-bit) hex digests when `hash: true` is passed. You can verify these hashes locally using [swift-murmur3](https://github.com/unibas-medfak/swift-murmur3).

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
        $0[DepotKit.self].list = { _, _, _, _ in
            [DepotListResponse(name: "mock.txt", type: .file, size: 10, modified: Date(), hash: "")]
        }
    }
)
func example() async throws {
    @Dependency(DepotKit.self) var depotKit
    let results = try await depotKit.list(atHost: "", withToken: "", path: "/", hash: false)
    #expect(results.count == 1)
}
```

## License

See [LICENSE](LICENSE) for details.
