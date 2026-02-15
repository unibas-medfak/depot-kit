import CustomDump
import Dependencies
import DependenciesTestSupport
import DepotKit
import Foundation
import Testing

let host = ""
let token = ""

@Suite(
    .enabled(if: !token.isEmpty, "Skipped: token is empty"),
    .dependencies {
        $0[DepotKit.self] = .liveValue
    }
)
struct DepotKitTests {
    @Dependency(DepotKit.self) var depotKit

    @Test func roundTrip() async throws {
        let id = UUID().uuidString.prefix(8)
        let folderA = "roundtrip-\(id)-a"
        let folderB = "roundtrip-\(id)-b"

        // 3 binary files: 2 in folderA, 1 in folderB
        let binary1 = Data((0..<64).map { _ in UInt8.random(in: 0...255) })
        let binary2 = Data((0..<128).map { _ in UInt8.random(in: 0...255) })
        let binary3 = Data((0..<256).map { _ in UInt8.random(in: 0...255) })

        // 2 text files: 1 in folderA, 1 in folderB
        let text1 = Data("Hello from text file 1".utf8)
        let text2 = Data("Hello from text file 2, slightly longer".utf8)

        // --- Upload all 5 files ---
        let r1 = try await depotKit.upload(
            toHost: host,
            withToken: token,
            file: binary1,
            asFileName: "bin1.dat",
            toPath: "/\(folderA)",
            hash: true
        )
        #expect(r1.bytes == binary1.count)

        let r2 = try await depotKit.upload(
            toHost: host,
            withToken: token,
            file: binary2,
            asFileName: "bin2.dat",
            toPath: "/\(folderA)",
            hash: true
        )
        #expect(r2.bytes == binary2.count)

        let r3 = try await depotKit.upload(
            toHost: host,
            withToken: token,
            file: binary3,
            asFileName: "bin3.dat",
            toPath: "/\(folderB)",
            hash: true
        )
        #expect(r3.bytes == binary3.count)

        let r4 = try await depotKit.upload(
            toHost: host,
            withToken: token,
            file: text1,
            asFileName: "note1.txt",
            toPath: "/\(folderA)",
            hash: true
        )
        #expect(r4.bytes == text1.count)

        let r5 = try await depotKit.upload(
            toHost: host,
            withToken: token,
            file: text2,
            asFileName: "note2.txt",
            toPath: "/\(folderB)",
            hash: true
        )
        #expect(r5.bytes == text2.count)

        // --- Verify both folders appear in root listing ---
        let rootResults = try await depotKit.list(atHost: host, withToken: token, path: "/", hash: true)
        let folderAEntry = rootResults.first { $0.name == folderA }
        let folderBEntry = rootResults.first { $0.name == folderB }
        #expect(folderAEntry != nil)
        #expect(folderAEntry?.type == .folder)
        #expect(folderBEntry != nil)
        #expect(folderBEntry?.type == .folder)

        // --- List folderA: expect 2 binary + 1 text ---
        let folderAResults = try await depotKit.list(
            atHost: host,
            withToken: token,
            path: "/\(folderA)/",
            hash: true
        )
        #expect(folderAResults.count == 3)
        #expect(folderAResults.contains { $0.name == "bin1.dat" && $0.size == binary1.count })
        #expect(folderAResults.contains { $0.name == "bin2.dat" && $0.size == binary2.count })
        #expect(folderAResults.contains { $0.name == "note1.txt" && $0.size == text1.count })

        // --- List folderB: expect 1 binary + 1 text ---
        let folderBResults = try await depotKit.list(
            atHost: host,
            withToken: token,
            path: "/\(folderB)/",
            hash: true
        )
        #expect(folderBResults.count == 2)
        #expect(folderBResults.contains { $0.name == "bin3.dat" && $0.size == binary3.count })
        #expect(folderBResults.contains { $0.name == "note2.txt" && $0.size == text2.count })

        // --- Delete folderA recursively ---
        try await depotKit.delete(fromHost: host, withToken: token, fileName: folderA)

        let rootAfterFolderDelete = try await depotKit.list(
            atHost: host,
            withToken: token,
            path: "/",
            hash: true
        )
        #expect(!rootAfterFolderDelete.contains { $0.name == folderA })
        #expect(rootAfterFolderDelete.contains { $0.name == folderB })

        // --- Delete folderB files individually ---
        try await depotKit.delete(
            fromHost: host,
            withToken: token,
            fileName: "\(folderB)/bin3.dat"
        )
        try await depotKit.delete(
            fromHost: host,
            withToken: token,
            fileName: "\(folderB)/note2.txt"
        )

        // folderB should now be empty or gone
        let folderBAfterDelete = try await depotKit.list(
            atHost: host,
            withToken: token,
            path: "/\(folderB)/",
            hash: true
        )
        #expect(folderBAfterDelete.isEmpty)

        // Clean up the empty folder
        try await depotKit.delete(fromHost: host, withToken: token, fileName: folderB)

        // --- Verify everything is gone from root ---
        let finalRoot = try await depotKit.list(atHost: host, withToken: token, path: "/", hash: true)
        #expect(!finalRoot.contains { $0.name == folderA })
        #expect(!finalRoot.contains { $0.name == folderB })
    }
}
