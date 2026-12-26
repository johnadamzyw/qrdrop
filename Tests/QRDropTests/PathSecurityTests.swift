import Foundation
import XCTest
@testable import QRDrop

final class PathSecurityTests: XCTestCase {
    private var tempRoot: URL!
    private var shareDir: URL!
    private var siblingDir: URL!
    private var siblingSecretFile: URL!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("QRDropPathSecurityTests-\(UUID().uuidString)")
        tempRoot = base
        shareDir = base.appendingPathComponent("share")
        siblingDir = base.appendingPathComponent("share-secret")
        siblingSecretFile = siblingDir.appendingPathComponent("secret.txt")

        try FileManager.default.createDirectory(at: shareDir.appendingPathComponent("sub"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: siblingDir, withIntermediateDirectories: true)

        try Data("ok".utf8).write(to: shareDir.appendingPathComponent("hello.txt"))
        try Data("nested".utf8).write(to: shareDir.appendingPathComponent("sub/nested.txt"))
        try Data("top-secret".utf8).write(to: siblingSecretFile)
    }

    override func tearDownWithError() throws {
        if let tempRoot {
            try? FileManager.default.removeItem(at: tempRoot)
        }
    }

    func testAllowsValidFilesAndSubdirectories() {
        let rootResult = PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: "hello.txt")
        guard case .success(let resolved) = rootResult else {
            return XCTFail("Expected hello.txt to succeed, got \(rootResult)")
        }
        XCTAssertTrue(resolved.path.hasSuffix("/share/hello.txt"))

        let nestedResult = PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: "sub/nested.txt")
        guard case .success(let nestedURL) = nestedResult else {
            return XCTFail("Expected sub/nested.txt to succeed, got \(nestedResult)")
        }
        XCTAssertTrue(nestedURL.path.hasSuffix("/share/sub/nested.txt"))
    }

    func testRejectsPathTraversalVariants() {
        let attacks = [
            "../share-secret/secret.txt",
            "../../etc/passwd",
            "sub/../../share-secret/secret.txt",
            "sub/..",
            "..",
            "/etc/passwd",
            "sub\\..\\secret.txt",
            "hello.txt\0.jpg"
        ]

        for attack in attacks {
            let result = PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: attack)
            XCTAssertEqual(result, .failure(.forbidden), "Expected 403 forbidden for path: \(attack)")
        }
    }

    func testRejectsDirectoryAndEmptyAndMissing() {
        XCTAssertEqual(PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: ""), .failure(.badRequest))
        XCTAssertEqual(PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: "sub"), .failure(.forbidden))
        XCTAssertEqual(PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: "missing.txt"), .failure(.notFound))
    }

    func testRejectsSymlinkEscapingToSiblingPrefixCollision() throws {
        let escapeLink = shareDir.appendingPathComponent("escape.txt")
        try FileManager.default.createSymbolicLink(at: escapeLink, withDestinationURL: siblingSecretFile)

        let result = PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: "escape.txt")
        XCTAssertEqual(result, .failure(.forbidden))
    }

    func testRejectsSymlinkToSystemFileAndDanglingEscape() throws {
        let etcLink = shareDir.appendingPathComponent("hosts-link")
        try FileManager.default.createSymbolicLink(at: etcLink, withDestinationURL: URL(fileURLWithPath: "/etc/hosts"))
        XCTAssertEqual(PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: "hosts-link"), .failure(.forbidden))

        let danglingLink = shareDir.appendingPathComponent("dangling-escape")
        try FileManager.default.createSymbolicLink(
            at: danglingLink,
            withDestinationURL: siblingDir.appendingPathComponent("does-not-exist.txt")
        )
        XCTAssertEqual(PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: "dangling-escape"), .failure(.forbidden))
    }

    func testAllowsSymlinkStayingInsideRoot() throws {
        let internalLink = shareDir.appendingPathComponent("internal-link.txt")
        try FileManager.default.createSymbolicLink(
            at: internalLink,
            withDestinationURL: shareDir.appendingPathComponent("sub/nested.txt")
        )

        let result = PathSecurity.resolveFileURL(rootURL: shareDir, relativePath: "internal-link.txt")
        guard case .success(let resolved) = result else {
            return XCTFail("Expected internal symlink to succeed, got \(result)")
        }
        XCTAssertEqual(resolved.lastPathComponent, "nested.txt")
    }
}
