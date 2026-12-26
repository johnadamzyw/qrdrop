import Darwin
import Foundation

enum UploadWriteError: Error, Equatable, Sendable {
    case insufficientStorage(String)
    case ioError(String)

    var httpStatusCode: Int {
        switch self {
        case .insufficientStorage: return 507
        case .ioError: return 500
        }
    }

    var httpReason: String {
        switch self {
        case .insufficientStorage: return "Insufficient Storage"
        case .ioError: return "Internal Server Error"
        }
    }

    var message: String {
        switch self {
        case .insufficientStorage(let msg), .ioError(let msg):
            return msg
        }
    }
}

enum UploadFileWriter {
    private static let namingLock = NSLock()
    private static let maxFilenameUTF8Bytes = 200

    /// Sanitize an untrusted upload filename:
    /// - Strip any directory prefixes across both `/` and `\` separators
    /// - Remove null bytes, control chars, `/`, `\`, `:`
    /// - Strip leading `.` to prevent hidden files or `.` / `..`
    /// - Fallback to `upload_<yyyyMMdd_HHmmss>` if empty after cleaning
    static func sanitizeFilename(_ rawName: String, now: Date = Date()) -> String {
        // Strip null bytes and ASCII control characters before splitting.
        let withoutControls = rawName.unicodeScalars.filter { scalar in
            let v = scalar.value
            return v != 0 && !(v < 0x20 || v == 0x7F)
        }
        let cleanedInput = String(String.UnicodeScalarView(withoutControls))

        // Take only the trailing path component across POSIX and Windows separators.
        let components = cleanedInput.split { $0 == "/" || $0 == "\\" }
        let trailing = components.last.map(String.init) ?? ""

        // Remove any remaining forbidden characters.
        let filteredScalars = trailing.unicodeScalars.filter { scalar in
            scalar != "/" && scalar != "\\" && scalar != ":" && scalar.value >= 0x20 && scalar.value != 0x7F
        }
        var candidate = String(String.UnicodeScalarView(filteredScalars))
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip leading dots (avoid `.hidden`, `.`, `..`) and re-trim whitespace.
        while candidate.hasPrefix(".") {
            candidate.removeFirst()
        }
        candidate = candidate.trimmingCharacters(in: .whitespacesAndNewlines)

        // Also avoid trailing dots/spaces (cross-platform friendliness).
        while candidate.hasSuffix(".") || candidate.hasSuffix(" ") {
            candidate.removeLast()
        }

        if candidate.isEmpty {
            return fallbackFilename(now: now)
        }

        return truncateIfNeeded(candidate, maxUTF8Bytes: maxFilenameUTF8Bytes)
    }

    static func fallbackFilename(now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        return "upload_\(formatter.string(from: now))"
    }

    /// Split a filename into `(stem, dotExtension)` while preserving base names without extension.
    static func splitStemAndExtension(_ filename: String) -> (stem: String, ext: String) {
        let ns = filename as NSString
        let ext = ns.pathExtension
        guard !ext.isEmpty else {
            return (filename, "")
        }
        let stem = ns.deletingPathExtension
        if stem.isEmpty {
            return (filename, "")
        }
        return (stem, ".\(ext)")
    }

    /// Return a non-existing destination URL inside `directoryURL`, appending ` (1)`, ` (2)`, ...
    /// when a file with the same name already exists.
    static func uniqueDestinationURL(
        in directoryURL: URL,
        sanitizedName: String,
        fileManager: FileManager = .default
    ) -> URL {
        let initial = directoryURL.appendingPathComponent(sanitizedName)
        if !fileManager.fileExists(atPath: initial.path) {
            return initial
        }

        let (stem, ext) = splitStemAndExtension(sanitizedName)
        var index = 1
        while true {
            let candidateName = "\(stem) (\(index))\(ext)"
            let candidateURL = directoryURL.appendingPathComponent(candidateName)
            if !fileManager.fileExists(atPath: candidateURL.path) {
                return candidateURL
            }
            index += 1
        }
    }

    /// Ensure the target directory exists and return its canonical URL.
    static func ensureDirectory(at url: URL, fileManager: FileManager = .default) throws -> URL {
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        return url.standardizedFileURL.resolvingSymlinksInPath()
    }

    /// Atomically move a completed `.part` file into `directoryURL` without ever overwriting
    /// an existing file (uses POSIX `link()` + `unlink()`, retrying on `EEXIST`).
    fileprivate static func commitAtomically(
        partURL: URL,
        into directoryURL: URL,
        preferredName: String
    ) throws -> URL {
        namingLock.lock()
        defer { namingLock.unlock() }

        let (stem, ext) = splitStemAndExtension(preferredName)
        var index = 0

        while true {
            let name = (index == 0) ? preferredName : "\(stem) (\(index))\(ext)"
            let targetURL = directoryURL.appendingPathComponent(name)
            let linkResult = link(partURL.path, targetURL.path)
            if linkResult == 0 {
                unlink(partURL.path)
                return targetURL
            }
            let err = errno
            if err == EEXIST {
                index += 1
                continue
            }
            if err == ENOSPC {
                throw UploadWriteError.insufficientStorage("磁盘空间不足，无法保存文件")
            }
            throw UploadWriteError.ioError("保存文件失败：\(String(cString: strerror(err)))")
        }
    }

    private static func truncateIfNeeded(_ filename: String, maxUTF8Bytes: Int) -> String {
        if filename.utf8.count <= maxUTF8Bytes {
            return filename
        }
        let (stem, ext) = splitStemAndExtension(filename)
        let extBytes = ext.utf8.count
        let budget = max(16, maxUTF8Bytes - extBytes)
        var truncated = ""
        var used = 0
        for ch in stem {
            let len = String(ch).utf8.count
            if used + len > budget { break }
            truncated.append(ch)
            used += len
        }
        let finalStem = truncated.isEmpty ? "upload" : truncated
        return finalStem + ext
    }
}

/// Streaming file writer that persists incoming chunks directly to a hidden `.<uuid>.part` file
/// inside the destination directory and atomically publishes it upon completion.
/// Automatically deletes the `.part` file on abort, error, or deallocation.
final class StreamingUploadSession: @unchecked Sendable {
    let directoryURL: URL
    let partURL: URL
    let preferredFilename: String
    private(set) var bytesWritten: Int64 = 0

    private var fd: Int32
    private var finalized = false
    private let lock = NSLock()

    init(directoryURL: URL, rawFilename: String) throws {
        let canonicalDir: URL
        do {
            canonicalDir = try UploadFileWriter.ensureDirectory(at: directoryURL)
        } catch {
            throw UploadWriteError.ioError("无法创建保存目录：\(error.localizedDescription)")
        }

        self.directoryURL = canonicalDir
        self.preferredFilename = UploadFileWriter.sanitizeFilename(rawFilename)

        let partName = ".\(UUID().uuidString).part"
        let partURL = canonicalDir.appendingPathComponent(partName)
        self.partURL = partURL

        let handle = open(partURL.path, O_WRONLY | O_CREAT | O_EXCL, S_IRUSR | S_IWUSR | S_IRGRP | S_IROTH)
        if handle < 0 {
            let err = errno
            if err == ENOSPC {
                throw UploadWriteError.insufficientStorage("磁盘空间不足，无法创建临时文件")
            }
            throw UploadWriteError.ioError("无法创建临时文件：\(String(cString: strerror(err)))")
        }
        self.fd = handle
    }

    deinit {
        abort()
    }

    func append(_ data: Data) throws {
        guard !data.isEmpty else { return }

        lock.lock()
        defer { lock.unlock() }
        guard !finalized, fd >= 0 else {
            throw UploadWriteError.ioError("写入会话已关闭")
        }

        try data.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress else { return }
            var total = 0
            let count = rawBuffer.count
            while total < count {
                let written = Darwin.write(fd, base.advanced(by: total), count - total)
                if written < 0 {
                    let err = errno
                    if err == EINTR { continue }
                    if err == ENOSPC {
                        throw UploadWriteError.insufficientStorage("磁盘空间不足，上传已中止")
                    }
                    throw UploadWriteError.ioError("写入文件失败：\(String(cString: strerror(err)))")
                }
                total += written
            }
        }
        bytesWritten += Int64(data.count)
    }

    func finish() throws -> (url: URL, savedName: String, bytes: Int64) {
        lock.lock()
        guard !finalized, fd >= 0 else {
            lock.unlock()
            throw UploadWriteError.ioError("写入会话已结束")
        }

        if fsync(fd) != 0 {
            let err = errno
            close(fd)
            fd = -1
            finalized = true
            unlink(partURL.path)
            lock.unlock()
            if err == ENOSPC {
                throw UploadWriteError.insufficientStorage("磁盘空间不足，无法刷盘保存")
            }
            throw UploadWriteError.ioError("同步文件到磁盘失败：\(String(cString: strerror(err)))")
        }

        close(fd)
        fd = -1
        finalized = true
        let finalBytes = bytesWritten
        lock.unlock()

        do {
            let destinationURL = try UploadFileWriter.commitAtomically(
                partURL: partURL,
                into: directoryURL,
                preferredName: preferredFilename
            )
            return (url: destinationURL, savedName: destinationURL.lastPathComponent, bytes: finalBytes)
        } catch {
            unlink(partURL.path)
            throw error
        }
    }

    func abort() {
        lock.lock()
        defer { lock.unlock() }
        guard !finalized else { return }
        finalized = true
        if fd >= 0 {
            close(fd)
            fd = -1
        }
        unlink(partURL.path)
    }
}
