import Darwin
import Foundation
import XCTest
@testable import QRDrop

final class FileShareServerTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("QRDropServerTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    // MARK: - Helpers

    private struct RawHTTPResponse {
        let statusCode: Int
        let headers: [String: String]
        let rawBody: Data

        var decodedBody: Data {
            if let te = headers["transfer-encoding"], te.lowercased().contains("chunked") {
                return decodeChunked(rawBody)
            }
            return rawBody
        }

        private func decodeChunked(_ data: Data) -> Data {
            var output = Data()
            var index = data.startIndex
            let crlf = Data("\r\n".utf8)

            while index < data.endIndex {
                guard let lineEnd = data[index...].range(of: crlf) else { break }
                let sizeStr = String(data: data[index..<lineEnd.lowerBound], encoding: .ascii)?
                    .trimmingCharacters(in: .whitespaces) ?? ""
                guard let chunkSize = Int(sizeStr, radix: 16) else { break }
                if chunkSize == 0 { break }
                let chunkStart = lineEnd.upperBound
                guard let chunkEnd = data.index(chunkStart, offsetBy: chunkSize, limitedBy: data.endIndex) else {
                    break
                }
                output.append(data[chunkStart..<chunkEnd])
                index = data.index(chunkEnd, offsetBy: 2, limitedBy: data.endIndex) ?? data.endIndex
            }
            return output
        }
    }

    private func sendRawHTTPRequest(
        port: UInt16,
        method: String = "GET",
        target: String,
        headers: [String: String] = [:]
    ) throws -> RawHTTPResponse {
        let sock = socket(AF_INET, SOCK_STREAM, 0)
        XCTAssertGreaterThanOrEqual(sock, 0)
        defer { close(sock) }

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")

        let connectResult = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard connectResult == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }

        var requestLines = ["\(method) \(target) HTTP/1.1", "Host: 127.0.0.1:\(port)"]
        for (k, v) in headers {
            requestLines.append("\(k): \(v)")
        }
        requestLines.append("Connection: close")
        requestLines.append("")
        requestLines.append("")

        let requestData = Data(requestLines.joined(separator: "\r\n").utf8)
        requestData.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress else { return }
            var totalSent = 0
            while totalSent < requestData.count {
                let sent = send(sock, base.advanced(by: totalSent), requestData.count - totalSent, 0)
                if sent <= 0 { break }
                totalSent += sent
            }
        }

        var received = Data()
        var chunk = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let n = recv(sock, &chunk, chunk.count, 0)
            if n > 0 {
                received.append(contentsOf: chunk[0..<n])
            } else {
                break
            }
        }

        let sep = Data("\r\n\r\n".utf8)
        guard let sepRange = received.range(of: sep) else {
            throw NSError(domain: "Test", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid HTTP response"])
        }

        let headerText = String(data: received[..<sepRange.lowerBound], encoding: .utf8) ?? ""
        let lines = headerText.split(separator: "\r\n", omittingEmptySubsequences: false)
        let statusParts = lines.first?.split(separator: " ") ?? []
        let statusCode = statusParts.count >= 2 ? (Int(statusParts[1]) ?? 0) : 0

        var parsedHeaders: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            parsedHeaders[key] = val
        }

        let bodyData = Data(received[sepRange.upperBound...])
        return RawHTTPResponse(statusCode: statusCode, headers: parsedHeaders, rawBody: bodyData)
    }

    // MARK: - Single File Tests

    private final class ByteCounter: @unchecked Sendable {
        private let lock = NSLock()
        private var total: Int64 = 0

        func add(_ count: Int64) {
            lock.lock()
            total += count
            lock.unlock()
        }

        func value() -> Int64 {
            lock.lock()
            defer { lock.unlock() }
            return total
        }
    }

    private final class DownloadEventRecorder: @unchecked Sendable {
        private let lock = NSLock()
        private var events: [(name: String, bytes: Int64, isArchive: Bool, isPartial: Bool)] = []

        func record(name: String, bytes: Int64, isArchive: Bool, isPartial: Bool) {
            lock.lock()
            events.append((name, bytes, isArchive, isPartial))
            lock.unlock()
        }

        func snapshot() -> [(name: String, bytes: Int64, isArchive: Bool, isPartial: Bool)] {
            lock.lock()
            defer { lock.unlock() }
            return events
        }
    }

    func testRootAndInvalidTokenReturn404AndLandingPageAndDownloadWork() async throws {
        // Create a >256KB file (400 KB) to exercise multiple 128 KB streaming chunks.
        let payloadSize = 400 * 1024 + 137
        let payload = Data((0..<payloadSize).map { UInt8($0 % 251) })
        let fileURL = tempDir.appendingPathComponent("测试 文件.bin")
        try payload.write(to: fileURL)

        let item = try ShareState.inspectItem(at: fileURL)
        let token = "Ab12Cd34"
        let server = FileShareServer()

        let byteCounter = ByteCounter()
        let downloadRecorder = DownloadEventRecorder()
        let port = try await server.start(item: item, token: token) { event in
            switch event {
            case .bytesTransferred(let count):
                byteCounter.add(count)
            case .fileDownloaded(let name, let bytes, let isArchive, let isPartial):
                downloadRecorder.record(name: name, bytes: bytes, isArchive: isArchive, isPartial: isPartial)
            default:
                break
            }
        }
        defer {
            Task { await server.stop() }
        }

        // 404 on root and wrong token
        XCTAssertEqual(try sendRawHTTPRequest(port: port, target: "/").statusCode, 404)
        XCTAssertEqual(try sendRawHTTPRequest(port: port, target: "/s/WRONGTOK/").statusCode, 404)

        // Landing page
        let landing = try sendRawHTTPRequest(port: port, target: "/s/\(token)/")
        XCTAssertEqual(landing.statusCode, 200)
        let html = String(data: landing.decodedBody, encoding: .utf8) ?? ""
        XCTAssertTrue(html.contains("测试 文件.bin"))
        XCTAssertTrue(html.contains("MicroMessenger"))
        XCTAssertTrue(html.contains("AlipayClient"))
        XCTAssertFalse(html.contains("http://"))
        XCTAssertFalse(html.contains("https://"))

        // Full streaming download
        let dl = try sendRawHTTPRequest(port: port, target: "/s/\(token)/download")
        XCTAssertEqual(dl.statusCode, 200)
        XCTAssertEqual(dl.headers["content-type"], "application/octet-stream")
        XCTAssertEqual(dl.headers["accept-ranges"], "bytes")
        XCTAssertEqual(dl.headers["content-disposition"], ContentDisposition.attachmentHeader(for: "测试 文件.bin"))
        XCTAssertEqual(dl.decodedBody, payload)

        // Give any final async event callback a brief moment if delivered asynchronously
        XCTAssertEqual(byteCounter.value(), Int64(payload.count))

        // Range 206: explicit start-end
        let r1 = try sendRawHTTPRequest(
            port: port,
            target: "/s/\(token)/download",
            headers: ["Range": "bytes=100-299"]
        )
        XCTAssertEqual(r1.statusCode, 206)
        XCTAssertEqual(r1.headers["content-range"], "bytes 100-299/\(payload.count)")
        XCTAssertEqual(r1.headers["content-length"], "200")
        XCTAssertEqual(r1.decodedBody, payload[100..<300])

        // Range 206: open-ended
        let start = payload.count - 500
        let r2 = try sendRawHTTPRequest(
            port: port,
            target: "/s/\(token)/download",
            headers: ["Range": "bytes=\(start)-"]
        )
        XCTAssertEqual(r2.statusCode, 206)
        XCTAssertEqual(r2.headers["content-range"], "bytes \(start)-\(payload.count - 1)/\(payload.count)")
        XCTAssertEqual(r2.decodedBody, payload[start..<payload.count])

        // Range 206: suffix
        let r3 = try sendRawHTTPRequest(
            port: port,
            target: "/s/\(token)/download",
            headers: ["Range": "bytes=-64"]
        )
        XCTAssertEqual(r3.statusCode, 206)
        XCTAssertEqual(r3.headers["content-range"], "bytes \(payload.count - 64)-\(payload.count - 1)/\(payload.count)")
        XCTAssertEqual(r3.decodedBody, payload[(payload.count - 64)..<payload.count])

        // Range 416: unsatisfiable
        let r4 = try sendRawHTTPRequest(
            port: port,
            target: "/s/\(token)/download",
            headers: ["Range": "bytes=\(payload.count + 10)-"]
        )
        XCTAssertEqual(r4.statusCode, 416)

        // HEAD returns headers without body
        let head = try sendRawHTTPRequest(port: port, method: "HEAD", target: "/s/\(token)/download")
        XCTAssertEqual(head.statusCode, 200)
        XCTAssertEqual(head.headers["content-length"], "\(payload.count)")
        XCTAssertTrue(head.decodedBody.isEmpty)

        // Verify download record count: 1 full + 3 Range (206), HEAD excluded
        let records = downloadRecorder.snapshot()
        XCTAssertEqual(records.count, 4)
        XCTAssertEqual(records[0].name, "测试 文件.bin")
        XCTAssertEqual(records[0].bytes, Int64(payload.count))
        XCTAssertFalse(records[0].isPartial)
        XCTAssertFalse(records[0].isArchive)
        XCTAssertTrue(records[1].isPartial)
        XCTAssertEqual(records[1].bytes, 200)

        await server.stop()
    }

    // MARK: - Folder Tests (Individual Files + Traversal/Symlink 403 + Streaming ZIP Store)

    func testFolderShareSecurityAndStreamingZip() async throws {
        let folder = tempDir.appendingPathComponent("分享目录")
        let subFolder = folder.appendingPathComponent("docs")
        let outsideFile = tempDir.appendingPathComponent("outside.txt")

        try FileManager.default.createDirectory(at: subFolder, withIntermediateDirectories: true)
        let alphaData = Data(String(repeating: "A", count: 8192).utf8)
        let chineseData = Data("你好，QRDrop 流式下载测试！".utf8)
        try alphaData.write(to: folder.appendingPathComponent("alpha.txt"))
        try chineseData.write(to: subFolder.appendingPathComponent("说明.txt"))
        try Data("TOP-SECRET".utf8).write(to: outsideFile)

        // Escaping symlink inside shared folder
        try FileManager.default.createSymbolicLink(
            at: folder.appendingPathComponent("evil-link.txt"),
            withDestinationURL: outsideFile
        )

        let item = try ShareState.inspectItem(at: folder)
        let token = "Fold1234"
        let server = FileShareServer()
        let folderDownloads = DownloadEventRecorder()
        let port = try await server.start(item: item, token: token) { event in
            if case .fileDownloaded(let name, let bytes, let isArchive, let isPartial) = event {
                folderDownloads.record(name: name, bytes: bytes, isArchive: isArchive, isPartial: isPartial)
            }
        }
        defer {
            Task { await server.stop() }
        }

        // Landing page lists valid files and archive.zip, not evil-link.txt
        let landing = try sendRawHTTPRequest(port: port, target: "/s/\(token)/")
        XCTAssertEqual(landing.statusCode, 200)
        let html = String(data: landing.decodedBody, encoding: .utf8) ?? ""
        XCTAssertTrue(html.contains("alpha.txt"), "Missing alpha.txt in HTML:\n\(html)")
        XCTAssertTrue(html.contains("docs/说明.txt"), "Missing docs/说明.txt in HTML:\n\(html)")
        XCTAssertTrue(html.contains("archive.zip"))
        XCTAssertFalse(html.contains("evil-link.txt"))

        // Download Chinese file individually
        let encodedSub = "docs/\(ContentDisposition.percentEncodePathSegment("说明.txt"))"
        let fileResp = try sendRawHTTPRequest(port: port, target: "/s/\(token)/files/\(encodedSub)")
        XCTAssertEqual(fileResp.statusCode, 200)
        XCTAssertEqual(fileResp.decodedBody, chineseData)
        XCTAssertEqual(fileResp.headers["content-disposition"], ContentDisposition.attachmentHeader(for: "说明.txt"))

        // Path traversal & escaping symlink must return 403
        XCTAssertEqual(
            try sendRawHTTPRequest(port: port, target: "/s/\(token)/files/../outside.txt").statusCode,
            403
        )
        XCTAssertEqual(
            try sendRawHTTPRequest(port: port, target: "/s/\(token)/files/%2e%2e%2foutside.txt").statusCode,
            403
        )
        XCTAssertEqual(
            try sendRawHTTPRequest(port: port, target: "/s/\(token)/files/evil-link.txt").statusCode,
            403
        )

        // Streaming ZIP Store archive
        let zipResp = try sendRawHTTPRequest(port: port, target: "/s/\(token)/archive.zip")
        XCTAssertEqual(zipResp.statusCode, 200)
        XCTAssertEqual(zipResp.headers["content-type"], "application/zip")
        XCTAssertEqual(zipResp.headers["transfer-encoding"]?.lowercased(), "chunked")

        let zipData = zipResp.decodedBody
        XCTAssertGreaterThan(zipData.count, 100)

        let zipFileURL = tempDir.appendingPathComponent("downloaded.zip")
        try zipData.write(to: zipFileURL)

        // Verify ZIP integrity and Store mode (0% compression) via /usr/bin/unzip
        let unzipTest = Process()
        unzipTest.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        unzipTest.arguments = ["-t", zipFileURL.path]
        let outPipe = Pipe()
        unzipTest.standardOutput = outPipe
        unzipTest.standardError = outPipe
        try unzipTest.run()
        unzipTest.waitUntilExit()
        XCTAssertEqual(unzipTest.terminationStatus, 0)

        // Verify Store method (unzip -lv shows "Stored")
        let unzipList = Process()
        unzipList.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        unzipList.arguments = ["-lv", zipFileURL.path]
        let listPipe = Pipe()
        unzipList.standardOutput = listPipe
        unzipList.standardError = listPipe
        try unzipList.run()
        let listOutputData = listPipe.fileHandleForReading.readDataToEndOfFile()
        unzipList.waitUntilExit()
        let listOutput = String(decoding: listOutputData, as: UTF8.self)
        XCTAssertTrue(listOutput.contains("Stored"), "Expected Store (uncompressed) entries, got:\n\(listOutput)")
        XCTAssertTrue(listOutput.contains("alpha.txt"))
        XCTAssertFalse(listOutput.contains("evil-link.txt"), "Escaping symlink must not be included in archive.zip")

        // Verify extracted file contents byte-for-byte
        let extractDir = tempDir.appendingPathComponent("extracted")
        try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)
        let unzipExtract = Process()
        unzipExtract.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        unzipExtract.arguments = ["-q", zipFileURL.path, "-d", extractDir.path]
        try unzipExtract.run()
        unzipExtract.waitUntilExit()
        XCTAssertEqual(unzipExtract.terminationStatus, 0)
        XCTAssertEqual(try Data(contentsOf: extractDir.appendingPathComponent("alpha.txt")), alphaData)
        XCTAssertEqual(try Data(contentsOf: extractDir.appendingPathComponent("docs/说明.txt")), chineseData)
        XCTAssertFalse(FileManager.default.fileExists(atPath: extractDir.appendingPathComponent("evil-link.txt").path))

        let folderRecords = folderDownloads.snapshot()
        XCTAssertEqual(folderRecords.count, 2)
        XCTAssertEqual(folderRecords[0].name, "说明.txt")
        XCTAssertFalse(folderRecords[0].isArchive)
        XCTAssertEqual(folderRecords[1].name, "分享目录.zip")
        XCTAssertTrue(folderRecords[1].isArchive)
        XCTAssertEqual(folderRecords[1].bytes, Int64(zipData.count))

        await server.stop()
    }
}
