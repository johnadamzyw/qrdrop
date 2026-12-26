import Darwin
import Foundation
import XCTest
@testable import QRDrop

final class UploadFlowTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("QRDropUploadTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    // MARK: - Unit Tests: Filename Sanitization & Collision Avoidance

    func testSanitizeFilenameStripsTraversalAndIllegalChars() {
        XCTAssertEqual(UploadFileWriter.sanitizeFilename("../../etc/passwd"), "passwd")
        XCTAssertEqual(UploadFileWriter.sanitizeFilename("a\\b\\c.txt"), "c.txt")
        XCTAssertEqual(UploadFileWriter.sanitizeFilename("C:\\Users\\alice\\photo.png"), "photo.png")
        XCTAssertEqual(UploadFileWriter.sanitizeFilename("bad:name\0with\u{07}ctrl.pdf"), "badnamewithctrl.pdf")
        XCTAssertEqual(UploadFileWriter.sanitizeFilename(".hidden"), "hidden")
        XCTAssertEqual(UploadFileWriter.sanitizeFilename("...secret.txt"), "secret.txt")
        XCTAssertEqual(UploadFileWriter.sanitizeFilename("中文 文件名😀.jpg"), "中文 文件名😀.jpg")
    }

    func testSanitizeFilenameFallbackWhenEmpty() {
        let fixedDate = Date(timeIntervalSince1970: 1_766_755_200) // deterministic format check
        let cases = ["", "   ", ".", "..", "...", "///", ":::"]
        for raw in cases {
            let name = UploadFileWriter.sanitizeFilename(raw, now: fixedDate)
            XCTAssertTrue(name.hasPrefix("upload_"), "Expected fallback for '\(raw)', got '\(name)'")
            XCTAssertEqual(name.count, "upload_yyyyMMdd_HHmmss".count)
        }
    }

    func testUniqueDestinationAvoidsOverwriting() throws {
        let file1 = UploadFileWriter.uniqueDestinationURL(in: tempDir, sanitizedName: "photo.jpg")
        XCTAssertEqual(file1.lastPathComponent, "photo.jpg")
        try Data("one".utf8).write(to: file1)

        let file2 = UploadFileWriter.uniqueDestinationURL(in: tempDir, sanitizedName: "photo.jpg")
        XCTAssertEqual(file2.lastPathComponent, "photo (1).jpg")
        try Data("two".utf8).write(to: file2)

        let file3 = UploadFileWriter.uniqueDestinationURL(in: tempDir, sanitizedName: "photo.jpg")
        XCTAssertEqual(file3.lastPathComponent, "photo (2).jpg")

        // Without extension
        let r1 = UploadFileWriter.uniqueDestinationURL(in: tempDir, sanitizedName: "readme")
        XCTAssertEqual(r1.lastPathComponent, "readme")
        try Data("r1".utf8).write(to: r1)

        let r2 = UploadFileWriter.uniqueDestinationURL(in: tempDir, sanitizedName: "readme")
        XCTAssertEqual(r2.lastPathComponent, "readme (1)")
    }

    func testStreamingUploadSessionCleansPartFileOnAbortAndDeinit() throws {
        // Explicit abort
        let s1 = try StreamingUploadSession(directoryURL: tempDir, rawFilename: "aborted.bin")
        try s1.append(Data("partial".utf8))
        XCTAssertTrue(FileManager.default.fileExists(atPath: s1.partURL.path))
        s1.abort()
        XCTAssertFalse(FileManager.default.fileExists(atPath: s1.partURL.path))

        // Implicit deinit without finish
        var capturedPartURL: URL?
        do {
            let s2 = try StreamingUploadSession(directoryURL: tempDir, rawFilename: "dropped.bin")
            try s2.append(Data("partial2".utf8))
            capturedPartURL = s2.partURL
            XCTAssertTrue(FileManager.default.fileExists(atPath: s2.partURL.path))
        }
        XCTAssertNotNil(capturedPartURL)
        XCTAssertFalse(FileManager.default.fileExists(atPath: capturedPartURL!.path))

        let remaining = try FileManager.default.contentsOfDirectory(atPath: tempDir.path)
        XCTAssertTrue(remaining.isEmpty)
    }

    // MARK: - Loopback HTTP Integration Helpers

    private struct RawHTTPResponse {
        let statusCode: Int
        let headers: [String: String]
        let body: Data
    }

    private func connectLoopback(port: UInt16) throws -> Int32 {
        let sock = socket(AF_INET, SOCK_STREAM, 0)
        XCTAssertGreaterThanOrEqual(sock, 0)
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")

        let res = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard res == 0 else {
            close(sock)
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        return sock
    }

    private func sendAll(_ data: Data, on sock: Int32) {
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var sentTotal = 0
            while sentTotal < data.count {
                let n = send(sock, base.advanced(by: sentTotal), data.count - sentTotal, 0)
                if n <= 0 { break }
                sentTotal += n
            }
        }
    }

    private func sendRequest(
        port: UInt16,
        method: String,
        target: String,
        headers: [String: String] = [:],
        body: Data = Data(),
        includeContentLength: Bool = true
    ) throws -> RawHTTPResponse {
        let sock = try connectLoopback(port: port)
        defer { close(sock) }

        var lines = ["\(method) \(target) HTTP/1.1", "Host: 127.0.0.1:\(port)"]
        for (k, v) in headers {
            lines.append("\(k): \(v)")
        }
        if includeContentLength && !body.isEmpty && headers["Content-Length"] == nil && headers["Transfer-Encoding"] == nil {
            lines.append("Content-Length: \(body.count)")
        }
        lines.append("Connection: close")
        lines.append("")
        lines.append("")

        sendAll(Data(lines.joined(separator: "\r\n").utf8), on: sock)
        if !body.isEmpty {
            sendAll(body, on: sock)
        }

        var received = Data()
        var buf = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let n = recv(sock, &buf, buf.count, 0)
            if n > 0 {
                received.append(contentsOf: buf[0..<n])
            } else {
                break
            }
        }

        let sep = Data("\r\n\r\n".utf8)
        guard let sepRange = received.range(of: sep) else {
            throw NSError(domain: "Test", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid HTTP response"])
        }
        let headerText = String(data: received[..<sepRange.lowerBound], encoding: .utf8) ?? ""
        let headerLines = headerText.split(separator: "\r\n", omittingEmptySubsequences: false)
        let statusParts = headerLines.first?.split(separator: " ") ?? []
        let statusCode = statusParts.count >= 2 ? (Int(statusParts[1]) ?? 0) : 0

        var parsedHeaders: [String: String] = [:]
        for line in headerLines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            parsedHeaders[line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()] =
                line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }

        return RawHTTPResponse(
            statusCode: statusCode,
            headers: parsedHeaders,
            body: Data(received[sepRange.upperBound...])
        )
    }

    private func parseJSON(_ data: Data) throws -> [String: Any] {
        let obj = try JSONSerialization.jsonObject(with: data, options: [])
        return (obj as? [String: Any]) ?? [:]
    }

    // MARK: - Receive Mode Integration Tests

    func testReceiveModeRoutingPageStreamingUploadAndCleanup() async throws {
        let server = FileShareServer()
        let token = "Recv5678"
        let port = try await server.start(mode: .receive(directoryURL: tempDir), token: token)
        defer {
            Task { await server.stop() }
        }

        // Route isolation: wrong token and send-mode routes must return 404
        XCTAssertEqual(try sendRequest(port: port, method: "GET", target: "/").statusCode, 404)
        XCTAssertEqual(try sendRequest(port: port, method: "GET", target: "/s/BADTOKEN/").statusCode, 404)
        XCTAssertEqual(try sendRequest(port: port, method: "GET", target: "/s/\(token)/download").statusCode, 404)
        XCTAssertEqual(try sendRequest(port: port, method: "GET", target: "/s/\(token)/archive.zip").statusCode, 404)
        XCTAssertEqual(try sendRequest(port: port, method: "GET", target: "/s/\(token)/files/a.txt").statusCode, 404)

        // Upload landing page
        let pageResp = try sendRequest(port: port, method: "GET", target: "/s/\(token)/")
        XCTAssertEqual(pageResp.statusCode, 200)
        let html = String(data: pageResp.body, encoding: .utf8) ?? ""
        XCTAssertTrue(html.contains("multiple"))
        XCTAssertTrue(html.contains("XMLHttpRequest"))
        XCTAssertTrue(html.contains("MicroMessenger"))
        XCTAssertTrue(html.contains("AlipayClient"))
        XCTAssertFalse(html.contains("http://"))
        XCTAssertFalse(html.contains("https://"))

        // Missing Content-Length rejected with 411
        let noLen = try sendRequest(
            port: port,
            method: "POST",
            target: "/s/\(token)/upload",
            headers: ["X-File-Name": "nolen.bin"],
            includeContentLength: false
        )
        XCTAssertEqual(noLen.statusCode, 411)

        // Large 1.2 MB streaming upload with traversal prefix + Chinese filename
        let largeSize = 1200 * 1024 + 77
        let largePayload = Data((0..<largeSize).map { UInt8(($0 * 31) % 251) })
        let encodedHeaderName = ContentDisposition.percentEncodePathSegment("../../测试 上传.bin")
        let uploadResp = try sendRequest(
            port: port,
            method: "POST",
            target: "/s/\(token)/upload",
            headers: [
                "Content-Type": "application/octet-stream",
                "X-File-Name": encodedHeaderName
            ],
            body: largePayload
        )
        XCTAssertEqual(uploadResp.statusCode, 200)
        let json1 = try parseJSON(uploadResp.body)
        XCTAssertEqual(json1["ok"] as? Bool, true)
        XCTAssertEqual(json1["savedName"] as? String, "测试 上传.bin")
        XCTAssertEqual((json1["bytes"] as? NSNumber)?.int64Value, Int64(largePayload.count))
        XCTAssertEqual(try Data(contentsOf: tempDir.appendingPathComponent("测试 上传.bin")), largePayload)

        // Query param ?filename=... fallback
        let fallbackData = Data("fallback-query".utf8)
        let queryResp = try sendRequest(
            port: port,
            method: "POST",
            target: "/s/\(token)/upload?filename=query-test.txt",
            headers: ["Content-Type": "application/octet-stream"],
            body: fallbackData
        )
        XCTAssertEqual(queryResp.statusCode, 200)
        let json2 = try parseJSON(queryResp.body)
        XCTAssertEqual(json2["savedName"] as? String, "query-test.txt")
        XCTAssertEqual(try Data(contentsOf: tempDir.appendingPathComponent("query-test.txt")), fallbackData)

        // Duplicate filename auto-rename (never overwrite)
        let dup1 = try sendRequest(
            port: port,
            method: "POST",
            target: "/s/\(token)/upload",
            headers: ["X-File-Name": "photo.jpg"],
            body: Data("first-photo".utf8)
        )
        let dup2 = try sendRequest(
            port: port,
            method: "POST",
            target: "/s/\(token)/upload",
            headers: ["X-File-Name": "photo.jpg"],
            body: Data("second-photo".utf8)
        )
        XCTAssertEqual(try parseJSON(dup1.body)["savedName"] as? String, "photo.jpg")
        XCTAssertEqual(try parseJSON(dup2.body)["savedName"] as? String, "photo (1).jpg")
        XCTAssertEqual(try Data(contentsOf: tempDir.appendingPathComponent("photo.jpg")), Data("first-photo".utf8))
        XCTAssertEqual(try Data(contentsOf: tempDir.appendingPathComponent("photo (1).jpg")), Data("second-photo".utf8))

        // Chunked Transfer-Encoding upload
        let chunkA = Data("hello ".utf8)
        let chunkB = Data("chunked world!".utf8)
        var chunkedBody = Data()
        chunkedBody.append(Data("\(String(chunkA.count, radix: 16))\r\n".utf8))
        chunkedBody.append(chunkA)
        chunkedBody.append(Data("\r\n".utf8))
        chunkedBody.append(Data("\(String(chunkB.count, radix: 16))\r\n".utf8))
        chunkedBody.append(chunkB)
        chunkedBody.append(Data("\r\n0\r\n\r\n".utf8))

        let chunkedResp = try sendRequest(
            port: port,
            method: "POST",
            target: "/s/\(token)/upload",
            headers: [
                "Content-Type": "application/octet-stream",
                "Transfer-Encoding": "chunked",
                "X-File-Name": "chunked.txt"
            ],
            body: chunkedBody
        )
        XCTAssertEqual(chunkedResp.statusCode, 200)
        XCTAssertEqual(try Data(contentsOf: tempDir.appendingPathComponent("chunked.txt")), Data("hello chunked world!".utf8))

        // Premature disconnect mid-upload: must NOT leave `.part` or partial file behind
        let sock = try connectLoopback(port: port)
        let truncatedHeader = """
        POST /s/\(token)/upload HTTP/1.1\r
        Host: 127.0.0.1:\(port)\r
        Content-Type: application/octet-stream\r
        X-File-Name: interrupted.bin\r
        Content-Length: 500000\r
        Connection: close\r
        \r\n
        """
        sendAll(Data(truncatedHeader.utf8), on: sock)
        sendAll(Data(repeating: 0xAA, count: 12_000), on: sock)
        close(sock)

        // Allow server a brief moment to detect EOF and remove `.part`
        try await Task.sleep(nanoseconds: 250_000_000)

        let entriesAfter = try FileManager.default.contentsOfDirectory(atPath: tempDir.path)
        XCTAssertFalse(entriesAfter.contains("interrupted.bin"), "Truncated upload must not be committed")
        let partFiles = entriesAfter.filter { $0.hasSuffix(".part") }
        XCTAssertTrue(partFiles.isEmpty, "Found leftover .part files: \(partFiles)")

        await server.stop()
    }
}
