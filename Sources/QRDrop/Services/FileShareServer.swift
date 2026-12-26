import Foundation
import Network

enum FileShareServerEvent: Sendable {
    case pageVisited
    case downloadStarted
    case bytesTransferred(Int64)
    case downloadFinished
    case fileDownloaded(clientIP: String, name: String, bytes: Int64, isArchive: Bool, isPartial: Bool)
    case fileReceived(url: URL, name: String, size: Int64)
}

enum ServerMode: Sendable {
    case send(SharedItem)
    case receive(directoryURL: URL)
}

enum ContentDisposition {
    /// Build an RFC 5987 compatible forced-download Content-Disposition header:
    /// `attachment; filename="download"; filename*=UTF-8''<percent-encoded>`
    static func attachmentHeader(for filename: String) -> String {
        let encoded = percentEncodeRFC5987(filename)
        return "attachment; filename=\"download\"; filename*=UTF-8''\(encoded)"
    }

    /// Percent-encode strictly per RFC 5987 `attr-char` rules:
    /// keep ALPHA / DIGIT / ! # $ & + - . ^ _ ` | ~ and encode all other UTF-8 bytes as uppercase %XX.
    static func percentEncodeRFC5987(_ value: String) -> String {
        let allowed: Set<UInt8> = Set(
            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!#$&+-.^_`|~".utf8
        )
        let hexDigits = Array("0123456789ABCDEF".utf8)
        var out: [UInt8] = []
        out.reserveCapacity(value.utf8.count * 2)

        for byte in value.utf8 {
            if allowed.contains(byte) {
                out.append(byte)
            } else {
                out.append(UInt8(ascii: "%"))
                out.append(hexDigits[Int(byte >> 4)])
                out.append(hexDigits[Int(byte & 0x0F)])
            }
        }
        return String(decoding: out, as: UTF8.self)
    }

    /// Percent-encode a URL path segment (RFC 3986 unreserved characters only).
    static func percentEncodePathSegment(_ value: String) -> String {
        let allowed: Set<UInt8> = Set(
            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~".utf8
        )
        let hexDigits = Array("0123456789ABCDEF".utf8)
        var out: [UInt8] = []
        out.reserveCapacity(value.utf8.count * 2)

        for byte in value.utf8 {
            if allowed.contains(byte) {
                out.append(byte)
            } else {
                out.append(UInt8(ascii: "%"))
                out.append(hexDigits[Int(byte >> 4)])
                out.append(hexDigits[Int(byte & 0x0F)])
            }
        }
        return String(decoding: out, as: UTF8.self)
    }
}

struct ByteRange: Equatable, Sendable {
    let start: Int64
    let end: Int64 // inclusive

    var length: Int64 { end - start + 1 }

    enum ParseResult: Equatable, Sendable {
        case none
        case range(ByteRange)
        case unsatisfiable
    }

    /// Parse a single HTTP `Range: bytes=...` header value against `totalSize`.
    static func parse(headerValue: String?, totalSize: Int64) -> ParseResult {
        guard let raw = headerValue?.trimmingCharacters(in: .whitespaces), !raw.isEmpty else {
            return .none
        }

        let lower = raw.lowercased()
        guard lower.hasPrefix("bytes=") else {
            return .none
        }

        let spec = String(raw.dropFirst("bytes=".count)).trimmingCharacters(in: .whitespaces)
        // Reject multi-range specs gracefully by falling back to full content or 416?
        // For simplicity, handle single range specs and ignore comma-separated multi-ranges.
        if spec.contains(",") {
            return .none
        }

        guard let dashIndex = spec.firstIndex(of: "-") else {
            return .unsatisfiable
        }

        let startPart = String(spec[..<dashIndex]).trimmingCharacters(in: .whitespaces)
        let endPart = String(spec[spec.index(after: dashIndex)...]).trimmingCharacters(in: .whitespaces)

        if totalSize <= 0 {
            return .unsatisfiable
        }

        // Suffix range: bytes=-N
        if startPart.isEmpty {
            guard let suffixLength = Int64(endPart), suffixLength > 0 else {
                return .unsatisfiable
            }
            if suffixLength >= totalSize {
                return .range(ByteRange(start: 0, end: totalSize - 1))
            }
            return .range(ByteRange(start: totalSize - suffixLength, end: totalSize - 1))
        }

        guard let start = Int64(startPart), start >= 0 else {
            return .unsatisfiable
        }
        guard start < totalSize else {
            return .unsatisfiable
        }

        // Open-ended range: bytes=start-
        if endPart.isEmpty {
            return .range(ByteRange(start: start, end: totalSize - 1))
        }

        guard let requestedEnd = Int64(endPart), requestedEnd >= start else {
            return .unsatisfiable
        }

        let clampedEnd = min(requestedEnd, totalSize - 1)
        return .range(ByteRange(start: start, end: clampedEnd))
    }
}

private struct ParsedHTTPRequest: Sendable {
    let method: String
    let rawTarget: String
    let headers: [String: String]

    var rawPath: String {
        if let queryIndex = rawTarget.firstIndex(of: "?") {
            return String(rawTarget[..<queryIndex])
        }
        return rawTarget
    }

    func queryParameter(_ key: String) -> String? {
        guard let queryIndex = rawTarget.firstIndex(of: "?") else { return nil }
        let query = rawTarget[rawTarget.index(after: queryIndex)...]
        for pair in query.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard let first = parts.first, String(first) == key else { continue }
            guard parts.count == 2 else { return "" }
            return String(parts[1]).removingPercentEncoding ?? String(parts[1])
        }
        return nil
    }

    func header(_ lowercasedName: String) -> String? {
        headers[lowercasedName]
    }
}

private final class ActiveConnectionRegistry: @unchecked Sendable {
    private let lock = NSLock()
    private var connections: [ObjectIdentifier: NWConnection] = [:]

    func register(_ connection: NWConnection) {
        lock.lock()
        connections[ObjectIdentifier(connection)] = connection
        lock.unlock()
    }

    func unregister(_ connection: NWConnection) {
        lock.lock()
        connections.removeValue(forKey: ObjectIdentifier(connection))
        lock.unlock()
    }

    func cancelAll() {
        lock.lock()
        let activeConnections = Array(connections.values)
        connections.removeAll()
        lock.unlock()

        for conn in activeConnections {
            conn.cancel()
        }
    }
}

actor FileShareServer {
    static let chunkSize = 128 * 1024 // 128 KB
    private static let maxHeaderBytes = 64 * 1024

    private let queue = DispatchQueue(label: "qrdrop.http.server", qos: .userInitiated, attributes: .concurrent)
    private var listener: NWListener?
    private let registry = ActiveConnectionRegistry()
    private var currentMode: ServerMode?
    private var currentToken: String?
    private var eventHandler: (@Sendable (FileShareServerEvent) -> Void)?

    /// Convenience wrapper for send mode (keeps existing callers and tests compatible).
    func start(
        item: SharedItem,
        token: String,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void = { _ in }
    ) async throws -> UInt16 {
        try await start(mode: .send(item), token: token, onEvent: onEvent)
    }

    /// Start listening on `0.0.0.0:0` in either send or receive mode and return the actual OS-assigned port.
    func start(
        mode: ServerMode,
        token: String,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void = { _ in }
    ) async throws -> UInt16 {
        stop()

        self.currentMode = mode
        self.currentToken = token
        self.eventHandler = onEvent

        let tcpOptions = NWProtocolTCP.Options()
        tcpOptions.noDelay = true
        let parameters = NWParameters(tls: nil, tcp: tcpOptions)
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.any), port: .any)

        let newListener = try NWListener(using: parameters)
        self.listener = newListener

        newListener.newConnectionHandler = { [weak self] connection in
            guard let self else {
                connection.cancel()
                return
            }
            Task {
                await self.acceptConnection(connection)
            }
        }

        let boundPort: UInt16 = try await withCheckedThrowingContinuation { continuation in
            let resumedLock = NSLock()
            var didResume = false

            let finish: (Result<UInt16, Error>) -> Void = { result in
                resumedLock.lock()
                defer { resumedLock.unlock() }
                guard !didResume else { return }
                didResume = true
                continuation.resume(with: result)
            }

            newListener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if let port = newListener.port?.rawValue, port > 0 {
                        finish(.success(port))
                    } else {
                        finish(.failure(NSError(
                            domain: "QRDrop.Server",
                            code: -1,
                            userInfo: [NSLocalizedDescriptionKey: "未能获取监听端口"]
                        )))
                    }
                case .failed(let error):
                    finish(.failure(error))
                case .cancelled:
                    finish(.failure(CancellationError()))
                default:
                    break
                }
            }

            newListener.start(queue: self.queue)
        }

        return boundPort
    }

    /// Atomically swap the active mode, token, and event handler without tearing down
    /// the listening socket when already bound (prevents UI flicker on mode switches).
    /// Returns the active port, or `nil` if the listener is not currently running.
    func updateActiveMode(
        mode: ServerMode,
        token: String,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void
    ) -> UInt16? {
        guard let listener, let port = listener.port?.rawValue, port > 0 else {
            return nil
        }
        registry.cancelAll()
        self.currentMode = mode
        self.currentToken = token
        self.eventHandler = onEvent
        return port
    }

    func stop() {
        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil
        registry.cancelAll()
        currentMode = nil
        currentToken = nil
        eventHandler = nil
    }

    private func acceptConnection(_ connection: NWConnection) {
        guard let mode = currentMode, let token = currentToken else {
            connection.cancel()
            return
        }
        let onEvent = eventHandler ?? { _ in }
        let registry = self.registry
        let queue = self.queue

        registry.register(connection)

        let task = Task.detached(priority: .userInitiated) {
            defer {
                registry.unregister(connection)
                connection.cancel()
            }

            do {
                try await Self.waitForReady(connection, on: queue)
                guard let (request, initialBody) = try await Self.readHTTPRequest(from: connection) else {
                    return
                }
                try await Self.handleRequest(
                    request,
                    initialBody: initialBody,
                    connection: connection,
                    mode: mode,
                    token: token,
                    onEvent: onEvent
                )
            } catch {
                // Connection closed/cancelled or client disconnected mid-transfer.
            }
        }

        connection.stateUpdateHandler = { state in
            switch state {
            case .failed, .cancelled:
                task.cancel()
            default:
                break
            }
        }
    }

    // MARK: - Request Routing

    private static func handleRequest(
        _ request: ParsedHTTPRequest,
        initialBody: Data,
        connection: NWConnection,
        mode: ServerMode,
        token: String,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void
    ) async throws {
        let method = request.method.uppercased()
        let isHead = (method == "HEAD")

        let rawPath = request.rawPath
        let basePrefix = "/s/\(token)"

        if rawPath == basePrefix && (method == "GET" || method == "HEAD") {
            let head = buildHeader(
                statusCode: 302,
                reason: "Found",
                headers: [
                    ("Location", "\(basePrefix)/"),
                    ("Content-Length", "0")
                ]
            )
            try await send(head, on: connection)
            return
        }

        guard rawPath.hasPrefix(basePrefix + "/") else {
            try await sendSimpleResponse(
                connection: connection,
                statusCode: 404,
                reason: "Not Found",
                body: Data("404 Not Found\n".utf8),
                isHead: isHead
            )
            return
        }

        let subPath = String(rawPath.dropFirst(basePrefix.count + 1))

        if subPath == "status" && (method == "GET" || method == "HEAD") {
            let modeName: String
            switch mode {
            case .send: modeName = "send"
            case .receive: modeName = "receive"
            }
            try await sendJSONResponse(
                connection: connection,
                statusCode: 200,
                reason: "OK",
                object: ["mode": modeName]
            )
            return
        }

        switch mode {
        case .receive(let directoryURL):
            if subPath.isEmpty || subPath == "index.html" {
                guard method == "GET" || method == "HEAD" else {
                    try await sendSimpleResponse(
                        connection: connection,
                        statusCode: 405,
                        reason: "Method Not Allowed",
                        body: Data("Method Not Allowed\n".utf8),
                        isHead: false
                    )
                    return
                }
                onEvent(.pageVisited)
                let html = UploadPageHTML.render(token: token)
                try await sendSimpleResponse(
                    connection: connection,
                    statusCode: 200,
                    reason: "OK",
                    contentType: "text/html; charset=utf-8",
                    body: Data(html.utf8),
                    isHead: isHead
                )
            } else if subPath == "upload" {
                guard method == "POST" else {
                    try await sendSimpleResponse(
                        connection: connection,
                        statusCode: 405,
                        reason: "Method Not Allowed",
                        body: Data("Method Not Allowed\n".utf8),
                        isHead: isHead
                    )
                    return
                }
                try await handleUpload(
                    request: request,
                    initialBody: initialBody,
                    directoryURL: directoryURL,
                    connection: connection,
                    onEvent: onEvent
                )
            } else {
                try await sendSimpleResponse(
                    connection: connection,
                    statusCode: 404,
                    reason: "Not Found",
                    body: Data("404 Not Found\n".utf8),
                    isHead: isHead
                )
            }
            return

        case .send(let item):
            guard method == "GET" || method == "HEAD" else {
                try await sendSimpleResponse(
                    connection: connection,
                    statusCode: 405,
                    reason: "Method Not Allowed",
                    body: Data("Method Not Allowed\n".utf8),
                    isHead: false
                )
                return
            }

            // Catch explicit traversal attempts right away.
            if subPath == ".." || subPath.hasPrefix("../") {
                try await sendSimpleResponse(
                    connection: connection,
                    statusCode: 403,
                    reason: "Forbidden",
                    body: Data("403 Forbidden\n".utf8),
                    isHead: isHead
                )
                return
            }

            switch item {
        case .file(let fileURL, let filename, _):
            if subPath.isEmpty || subPath == "index.html" {
                onEvent(.pageVisited)
                let html = LandingPageHTML.render(item: item, token: token)
                try await sendSimpleResponse(
                    connection: connection,
                    statusCode: 200,
                    reason: "OK",
                    contentType: "text/html; charset=utf-8",
                    body: Data(html.utf8),
                    isHead: isHead
                )
            } else if subPath == "download" {
                let isPrefetch = Self.isPrefetchOrPreview(request)
                try await streamFile(
                    at: fileURL,
                    downloadName: filename,
                    rangeHeader: request.header("range"),
                    isHead: isHead,
                    isPrefetchOrPreview: isPrefetch,
                    connection: connection,
                    onEvent: onEvent
                )
            } else {
                try await sendSimpleResponse(
                    connection: connection,
                    statusCode: 404,
                    reason: "Not Found",
                    body: Data("404 Not Found\n".utf8),
                    isHead: isHead
                )
            }

        case .folder(let rootURL, let folderName, let files, _):
            if subPath.isEmpty || subPath == "index.html" {
                onEvent(.pageVisited)
                let html = LandingPageHTML.render(item: item, token: token)
                try await sendSimpleResponse(
                    connection: connection,
                    statusCode: 200,
                    reason: "OK",
                    contentType: "text/html; charset=utf-8",
                    body: Data(html.utf8),
                    isHead: isHead
                )
            } else if subPath == "archive.zip" {
                try await streamZipArchive(
                    rootURL: rootURL,
                    folderName: folderName,
                    files: files,
                    isHead: isHead,
                    connection: connection,
                    onEvent: onEvent
                )
            } else if subPath.hasPrefix("files/") {
                let encodedRelative = String(subPath.dropFirst("files/".count))
                guard let decodedRelative = encodedRelative.removingPercentEncoding else {
                    try await sendSimpleResponse(
                        connection: connection,
                        statusCode: 400,
                        reason: "Bad Request",
                        body: Data("400 Bad Request\n".utf8),
                        isHead: isHead
                    )
                    return
                }

                switch PathSecurity.resolveFileURL(rootURL: rootURL, relativePath: decodedRelative) {
                case .success(let resolvedFileURL):
                    let downloadName = URL(fileURLWithPath: decodedRelative).lastPathComponent
                    let isPrefetch = Self.isPrefetchOrPreview(request)
                    try await streamFile(
                        at: resolvedFileURL,
                        downloadName: downloadName.isEmpty ? resolvedFileURL.lastPathComponent : downloadName,
                        rangeHeader: request.header("range"),
                        isHead: isHead,
                        isPrefetchOrPreview: isPrefetch,
                        connection: connection,
                        onEvent: onEvent
                    )
                case .failure(.forbidden):
                    try await sendSimpleResponse(
                        connection: connection,
                        statusCode: 403,
                        reason: "Forbidden",
                        body: Data("403 Forbidden\n".utf8),
                        isHead: isHead
                    )
                case .failure(.notFound):
                    try await sendSimpleResponse(
                        connection: connection,
                        statusCode: 404,
                        reason: "Not Found",
                        body: Data("404 Not Found\n".utf8),
                        isHead: isHead
                    )
                case .failure(.badRequest):
                    try await sendSimpleResponse(
                        connection: connection,
                        statusCode: 400,
                        reason: "Bad Request",
                        body: Data("400 Bad Request\n".utf8),
                        isHead: isHead
                    )
                }
            } else {
                let decoded = subPath.removingPercentEncoding ?? subPath
                if decoded.split(separator: "/").contains("..") {
                    try await sendSimpleResponse(
                        connection: connection,
                        statusCode: 403,
                        reason: "Forbidden",
                        body: Data("403 Forbidden\n".utf8),
                        isHead: isHead
                    )
                } else {
                    try await sendSimpleResponse(
                        connection: connection,
                        statusCode: 404,
                        reason: "Not Found",
                        body: Data("404 Not Found\n".utf8),
                        isHead: isHead
                    )
                }
            }
        }
        }
    }

    // MARK: - Streaming File Upload (Receive Mode)

    private static func handleUpload(
        request: ParsedHTTPRequest,
        initialBody: Data,
        directoryURL: URL,
        connection: NWConnection,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void
    ) async throws {
        let rawFilename = extractUploadFilename(from: request)

        let isChunked = request.header("transfer-encoding")?.lowercased().contains("chunked") == true
        let expectedLength: Int64?
        if isChunked {
            expectedLength = nil
        } else if let lengthHeader = request.header("content-length"),
                  let parsed = Int64(lengthHeader),
                  parsed >= 0 {
            expectedLength = parsed
        } else {
            try await sendJSONResponse(
                connection: connection,
                statusCode: 411,
                reason: "Length Required",
                object: ["ok": false, "error": "缺少有效的 Content-Length 请求头"]
            )
            return
        }

        let writer: StreamingUploadSession
        do {
            writer = try StreamingUploadSession(directoryURL: directoryURL, rawFilename: rawFilename)
        } catch let err as UploadWriteError {
            try await sendJSONResponse(
                connection: connection,
                statusCode: err.httpStatusCode,
                reason: err.httpReason,
                object: ["ok": false, "error": err.message]
            )
            return
        } catch {
            try await sendJSONResponse(
                connection: connection,
                statusCode: 500,
                reason: "Internal Server Error",
                object: ["ok": false, "error": error.localizedDescription]
            )
            return
        }

        // Abort automatically cleans up the hidden `.part` file if we exit before `finish()`.
        defer { writer.abort() }

        onEvent(.downloadStarted)
        defer { onEvent(.downloadFinished) }

        if request.header("expect")?.lowercased() == "100-continue" {
            try await send(Data("HTTP/1.1 100 Continue\r\n\r\n".utf8), on: connection)
        }

        do {
            if isChunked {
                try await streamChunkedBody(
                    initialBody: initialBody,
                    connection: connection,
                    writer: writer,
                    onEvent: onEvent
                )
            } else if let totalLength = expectedLength {
                try await streamFixedLengthBody(
                    initialBody: initialBody,
                    expectedLength: totalLength,
                    connection: connection,
                    writer: writer,
                    onEvent: onEvent
                )
            }
        } catch let err as UploadWriteError {
            writer.abort()
            try? await sendJSONResponse(
                connection: connection,
                statusCode: err.httpStatusCode,
                reason: err.httpReason,
                object: ["ok": false, "error": err.message]
            )
            return
        } catch {
            // Client disconnected or stream truncated mid-upload: discard `.part` cleanly.
            writer.abort()
            return
        }

        do {
            let result = try writer.finish()
            onEvent(.fileReceived(url: result.url, name: result.savedName, size: result.bytes))
            try await sendJSONResponse(
                connection: connection,
                statusCode: 200,
                reason: "OK",
                object: [
                    "ok": true,
                    "savedName": result.savedName,
                    "bytes": result.bytes
                ]
            )
        } catch let err as UploadWriteError {
            writer.abort()
            try? await sendJSONResponse(
                connection: connection,
                statusCode: err.httpStatusCode,
                reason: err.httpReason,
                object: ["ok": false, "error": err.message]
            )
        } catch {
            writer.abort()
            try? await sendJSONResponse(
                connection: connection,
                statusCode: 500,
                reason: "Internal Server Error",
                object: ["ok": false, "error": error.localizedDescription]
            )
        }
    }

    private static func extractUploadFilename(from request: ParsedHTTPRequest) -> String {
        if let headerName = request.header("x-file-name"), !headerName.isEmpty {
            return headerName.removingPercentEncoding ?? headerName
        }
        if let queryName = request.queryParameter("filename"), !queryName.isEmpty {
            return queryName
        }
        return ""
    }

    private static func streamFixedLengthBody(
        initialBody: Data,
        expectedLength: Int64,
        connection: NWConnection,
        writer: StreamingUploadSession,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void
    ) async throws {
        var remaining = expectedLength

        if remaining > 0 && !initialBody.isEmpty {
            let take = Int(min(Int64(initialBody.count), remaining))
            let slice = initialBody.prefix(take)
            try autoreleasepool {
                try writer.append(Data(slice))
            }
            remaining -= Int64(take)
            onEvent(.bytesTransferred(Int64(take)))
        }

        while remaining > 0 {
            try Task.checkCancellation()
            let readCap = Int(min(Int64(chunkSize), remaining))
            guard let chunk = try await receive(on: connection, maxLength: readCap), !chunk.isEmpty else {
                // Premature EOF before Content-Length completed.
                throw CancellationError()
            }
            try autoreleasepool {
                try writer.append(chunk)
            }
            let count = Int64(chunk.count)
            remaining -= count
            onEvent(.bytesTransferred(count))
        }
    }

    private static func streamChunkedBody(
        initialBody: Data,
        connection: NWConnection,
        writer: StreamingUploadSession,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void
    ) async throws {
        let crlf = Data("\r\n".utf8)
        var buffer = initialBody

        func ensureAvailable(_ minBytes: Int) async throws {
            while buffer.count < minBytes {
                try Task.checkCancellation()
                guard let more = try await receive(on: connection, maxLength: chunkSize), !more.isEmpty else {
                    throw CancellationError()
                }
                buffer.append(more)
            }
        }

        while true {
            // Read chunk-size line terminated by CRLF.
            var lineRange: Range<Data.Index>?
            while true {
                if let found = buffer.range(of: crlf) {
                    lineRange = found
                    break
                }
                if buffer.count > 4096 {
                    throw UploadWriteError.ioError("分块传输头格式无效")
                }
                try Task.checkCancellation()
                guard let more = try await receive(on: connection, maxLength: chunkSize), !more.isEmpty else {
                    throw CancellationError()
                }
                buffer.append(more)
            }

            guard let foundRange = lineRange else { throw CancellationError() }
            let sizeLine = String(data: buffer[..<foundRange.lowerBound], encoding: .ascii)?
                .split(separator: ";", maxSplits: 1).first?
                .trimmingCharacters(in: .whitespaces) ?? ""
            buffer.removeSubrange(buffer.startIndex..<foundRange.upperBound)

            guard let chunkLength = Int(sizeLine, radix: 16), chunkLength >= 0 else {
                throw UploadWriteError.ioError("分块大小无效")
            }

            if chunkLength == 0 {
                // Consume trailing CRLF cleanly (best-effort).
                break
            }

            var remaining = chunkLength
            while remaining > 0 {
                if buffer.isEmpty {
                    try Task.checkCancellation()
                    guard let more = try await receive(on: connection, maxLength: chunkSize), !more.isEmpty else {
                        throw CancellationError()
                    }
                    buffer.append(more)
                }
                let take = min(remaining, buffer.count)
                let chunk = buffer.prefix(take)
                try autoreleasepool {
                    try writer.append(Data(chunk))
                }
                buffer.removeFirst(take)
                remaining -= take
                onEvent(.bytesTransferred(Int64(take)))
            }

            // Consume trailing CRLF after chunk payload.
            try await ensureAvailable(2)
            buffer.removeFirst(2)
        }
    }

    private static func isPrefetchOrPreview(_ request: ParsedHTTPRequest) -> Bool {
        request.header("purpose")?.lowercased().contains("prefetch") == true ||
        request.header("sec-purpose")?.lowercased().contains("prefetch") == true ||
        request.header("x-purpose")?.lowercased().contains("preview") == true
    }

    private static func streamFile(
        at fileURL: URL,
        downloadName: String,
        rangeHeader: String?,
        isHead: Bool,
        isPrefetchOrPreview: Bool,
        connection: NWConnection,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void
    ) async throws {
        let attributes: [FileAttributeKey: Any]
        do {
            attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        } catch {
            try await sendSimpleResponse(
                connection: connection,
                statusCode: 404,
                reason: "Not Found",
                body: Data("404 Not Found\n".utf8),
                isHead: isHead
            )
            return
        }

        let totalSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        let disposition = ContentDisposition.attachmentHeader(for: downloadName)

        let startOffset: Int64
        let contentLength: Int64
        let statusCode: Int
        let reason: String
        var extraHeaders: [(String, String)] = [
            ("Content-Type", "application/octet-stream"),
            ("Content-Disposition", disposition),
            ("Accept-Ranges", "bytes"),
            ("Cache-Control", "no-store")
        ]

        switch ByteRange.parse(headerValue: rangeHeader, totalSize: totalSize) {
        case .none:
            statusCode = 200
            reason = "OK"
            startOffset = 0
            contentLength = totalSize
        case .range(let byteRange):
            statusCode = 206
            reason = "Partial Content"
            startOffset = byteRange.start
            contentLength = byteRange.length
            extraHeaders.append(("Content-Range", "bytes \(byteRange.start)-\(byteRange.end)/\(totalSize)"))
        case .unsatisfiable:
            let head = buildHeader(
                statusCode: 416,
                reason: "Range Not Satisfiable",
                headers: [
                    ("Accept-Ranges", "bytes"),
                    ("Content-Range", "bytes */\(totalSize)"),
                    ("Content-Length", "0")
                ]
            )
            try await send(head, on: connection)
            return
        }

        let isFullRange = (statusCode == 206 && startOffset == 0 && contentLength == totalSize)
        let isPartial = (statusCode == 206 && !isFullRange)
        let isRangeProbe = (statusCode == 206 && startOffset == 0 && contentLength <= 65_536 && totalSize > contentLength)
        extraHeaders.append(("Content-Length", "\(contentLength)"))
        let headerData = buildHeader(statusCode: statusCode, reason: reason, headers: extraHeaders)
        try await send(headerData, on: connection)

        guard !isHead else {
            return
        }

        if contentLength == 0 {
            if !isPrefetchOrPreview {
                let clientIP = Self.clientAddress(of: connection)
                onEvent(.fileDownloaded(clientIP: clientIP, name: downloadName, bytes: 0, isArchive: false, isPartial: isPartial))
            }
            return
        }

        let fileHandle = try FileHandle(forReadingFrom: fileURL)
        defer { try? fileHandle.close() }

        onEvent(.downloadStarted)
        defer { onEvent(.downloadFinished) }

        try fileHandle.seek(toOffset: UInt64(startOffset))

        var sentTotal: Int64 = 0
        var remaining = contentLength
        while remaining > 0 {
            try Task.checkCancellation()
            let readSize = Int(min(Int64(chunkSize), remaining))
            let chunk: Data? = autoreleasepool {
                try? fileHandle.read(upToCount: readSize)
            }
            guard let data = chunk, !data.isEmpty else {
                break
            }
            try await send(data, on: connection)
            let sentCount = Int64(data.count)
            remaining -= sentCount
            sentTotal += sentCount
            onEvent(.bytesTransferred(sentCount))
        }

        if sentTotal == contentLength && !isRangeProbe && !isPrefetchOrPreview {
            let clientIP = Self.clientAddress(of: connection)
            onEvent(.fileDownloaded(clientIP: clientIP, name: downloadName, bytes: sentTotal, isArchive: false, isPartial: isPartial))
        }
    }

    // MARK: - Streaming ZIP Store Archive

    private static func streamZipArchive(
        rootURL: URL,
        folderName: String,
        files: [SharedFileEntry],
        isHead: Bool,
        connection: NWConnection,
        onEvent: @escaping @Sendable (FileShareServerEvent) -> Void
    ) async throws {
        let zipFilename = folderName.hasSuffix(".zip") ? folderName : "\(folderName).zip"
        let disposition = ContentDisposition.attachmentHeader(for: zipFilename)

        let headerData = buildHeader(
            statusCode: 200,
            reason: "OK",
            headers: [
                ("Content-Type", "application/zip"),
                ("Content-Disposition", disposition),
                ("Cache-Control", "no-store"),
                ("Transfer-Encoding", "chunked")
            ]
        )
        try await send(headerData, on: connection)

        guard !isHead else {
            return
        }

        onEvent(.downloadStarted)
        defer { onEvent(.downloadFinished) }

        var archiveBytes: Int64 = 0
        try await ZipStreamProvider.streamStoreArchive(rootURL: rootURL, entries: files) { chunk in
            guard !chunk.isEmpty else { return }
            let chunkHeader = Data("\(String(chunk.count, radix: 16))\r\n".utf8)
            let chunkFooter = Data("\r\n".utf8)
            var frame = Data(capacity: chunkHeader.count + chunk.count + chunkFooter.count)
            frame.append(chunkHeader)
            frame.append(chunk)
            frame.append(chunkFooter)
            try await send(frame, on: connection)
            let count = Int64(chunk.count)
            archiveBytes += count
            onEvent(.bytesTransferred(count))
        }

        try await send(Data("0\r\n\r\n".utf8), on: connection)
        let clientIP = Self.clientAddress(of: connection)
        onEvent(.fileDownloaded(clientIP: clientIP, name: zipFilename, bytes: archiveBytes, isArchive: true, isPartial: false))
    }

    private static func clientAddress(of connection: NWConnection) -> String {
        if case .hostPort(let host, _) = connection.endpoint {
            switch host {
            case .ipv4(let addr):
                return "\(addr)"
            case .ipv6(let addr):
                return "\(addr)"
            case .name(let name, _):
                return name
            @unknown default:
                return "unknown"
            }
        }
        return "unknown"
    }

    // MARK: - Low-level HTTP / NWConnection Helpers

    private static func sendSimpleResponse(
        connection: NWConnection,
        statusCode: Int,
        reason: String,
        contentType: String = "text/plain; charset=utf-8",
        body: Data,
        isHead: Bool
    ) async throws {
        let header = buildHeader(
            statusCode: statusCode,
            reason: reason,
            headers: [
                ("Content-Type", contentType),
                ("Content-Length", "\(body.count)"),
                ("Cache-Control", "no-store")
            ]
        )
        try await send(header, on: connection)
        if !isHead && !body.isEmpty {
            try await send(body, on: connection)
        }
    }

    private static func sendJSONResponse(
        connection: NWConnection,
        statusCode: Int,
        reason: String,
        object: [String: Any]
    ) async throws {
        let body = (try? JSONSerialization.data(withJSONObject: object, options: []))
            ?? Data("{\"ok\":false,\"error\":\"JSON serialization error\"}".utf8)
        try await sendSimpleResponse(
            connection: connection,
            statusCode: statusCode,
            reason: reason,
            contentType: "application/json; charset=utf-8",
            body: body,
            isHead: false
        )
    }

    private static func buildHeader(
        statusCode: Int,
        reason: String,
        headers: [(String, String)]
    ) -> Data {
        var lines: [String] = ["HTTP/1.1 \(statusCode) \(reason)"]
        for (name, value) in headers {
            lines.append("\(name): \(value)")
        }
        lines.append("Connection: close")
        lines.append("")
        lines.append("")
        return Data(lines.joined(separator: "\r\n").utf8)
    }

    private static func waitForReady(_ connection: NWConnection, on queue: DispatchQueue) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let lock = NSLock()
            var finished = false

            let complete: (Result<Void, Error>) -> Void = { result in
                lock.lock()
                defer { lock.unlock() }
                guard !finished else { return }
                finished = true
                continuation.resume(with: result)
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    complete(.success(()))
                case .failed(let error):
                    complete(.failure(error))
                case .cancelled:
                    complete(.failure(CancellationError()))
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
    }

    private static func readHTTPRequest(from connection: NWConnection) async throws -> (ParsedHTTPRequest, Data)? {
        var buffer = Data()
        let delimiter = Data("\r\n\r\n".utf8)

        while buffer.count < maxHeaderBytes {
            try Task.checkCancellation()
            guard let chunk = try await receive(on: connection, maxLength: 8192), !chunk.isEmpty else {
                return nil
            }
            buffer.append(chunk)
            if let range = buffer.range(of: delimiter) {
                let headerData = buffer[..<range.lowerBound]
                let initialBody = Data(buffer[range.upperBound...])
                guard let headerText = String(data: headerData, encoding: .utf8)
                        ?? String(data: headerData, encoding: .isoLatin1) else {
                    return nil
                }
                guard let parsed = parseHeaderText(headerText) else {
                    return nil
                }
                return (parsed, initialBody)
            }
        }
        return nil
    }

    private static func parseHeaderText(_ text: String) -> ParsedHTTPRequest? {
        let lines = text.split(separator: "\r\n", omittingEmptySubsequences: false)
        guard let requestLine = lines.first else { return nil }
        let parts = requestLine.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
        guard parts.count >= 2 else { return nil }

        let method = String(parts[0])
        let target = String(parts[1])

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[name] = value
        }

        return ParsedHTTPRequest(method: method, rawTarget: target, headers: headers)
    }

    private static func receive(on connection: NWConnection, maxLength: Int) async throws -> Data? {
        try await withCheckedThrowingContinuation { continuation in
            connection.receive(minimumIncompleteLength: 1, maximumLength: maxLength) { content, _, isComplete, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let content, !content.isEmpty {
                    continuation.resume(returning: content)
                } else if isComplete {
                    continuation.resume(returning: nil)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private static func send(_ data: Data, on connection: NWConnection) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            })
        }
    }
}
