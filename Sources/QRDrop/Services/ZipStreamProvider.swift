import Foundation
import zlib

/// Streams a Store-mode (compression method 0, uncompressed) ZIP archive directly over HTTP
/// in 128 KB chunks without creating any temporary `.zip` file on disk.
///
/// Uses ZIP general-purpose flags `0x0808` (data descriptor + UTF-8 filenames) so local file
/// headers do not require seeking back after reading each file, unlike macOS `/usr/bin/zip -0`
/// which rejects pipe output.
enum ZipStreamProvider {
    private static let chunkSize = 128 * 1024

    private struct CentralDirectoryEntry {
        let nameBytes: [UInt8]
        let crc32: UInt32
        let size: UInt32
        let localHeaderOffset: UInt32
        let dosTime: UInt16
        let dosDate: UInt16
        let externalAttributes: UInt32
    }

    static func streamStoreArchive(
        rootURL: URL,
        entries: [SharedFileEntry],
        writeChunk: (Data) async throws -> Void
    ) async throws {
        let canonicalRoot = PathSecurity.canonicalRootURL(rootURL)
        var offset: UInt64 = 0
        var centralDirectory: [CentralDirectoryEntry] = []
        centralDirectory.reserveCapacity(entries.count)

        for entry in entries {
            try Task.checkCancellation()

            // Re-validate every file through PathSecurity so escaping symlinks are never archived.
            guard case .success(let resolvedURL) = PathSecurity.resolveFileURL(
                rootURL: canonicalRoot,
                relativePath: entry.relativePath
            ) else {
                continue
            }

            let fileHandle: FileHandle
            do {
                fileHandle = try FileHandle(forReadingFrom: resolvedURL)
            } catch {
                continue
            }
            defer { try? fileHandle.close() }

            let attributes = try? FileManager.default.attributesOfItem(atPath: resolvedURL.path)
            let modDate = (attributes?[.modificationDate] as? Date) ?? Date()
            let (dosTime, dosDate) = dosDateTime(from: modDate)
            let posixPerm = (attributes?[.posixPermissions] as? NSNumber)?.uint16Value ?? 0o644
            let externalAttr = (UInt32(0o100000 | posixPerm)) << 16

            let nameBytes = Array(entry.relativePath.utf8)
            guard nameBytes.count <= Int(UInt16.max) else { continue }
            guard offset <= UInt64(UInt32.max) else {
                throw NSError(
                    domain: "QRDrop.Zip",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "归档大小超过标准 ZIP 4GB 限制"]
                )
            }

            let localHeaderOffset = UInt32(offset)
            let localHeader = buildLocalFileHeader(
                nameBytes: nameBytes,
                dosTime: dosTime,
                dosDate: dosDate
            )
            try await writeChunk(localHeader)
            offset += UInt64(localHeader.count)

            // Stream file contents in 128 KB chunks while updating CRC-32.
            var crc: uLong = zlib.crc32(0, nil, 0)
            var fileSize: UInt64 = 0

            while true {
                try Task.checkCancellation()
                let chunk: Data? = autoreleasepool {
                    try? fileHandle.read(upToCount: chunkSize)
                }
                guard let data = chunk, !data.isEmpty else { break }

                crc = data.withUnsafeBytes { rawBuffer in
                    guard let base = rawBuffer.bindMemory(to: Bytef.self).baseAddress else {
                        return crc
                    }
                    return zlib.crc32(crc, base, uInt(data.count))
                }
                fileSize += UInt64(data.count)
                offset += UInt64(data.count)
                try await writeChunk(data)
            }

            guard fileSize <= UInt64(UInt32.max) else {
                throw NSError(
                    domain: "QRDrop.Zip",
                    code: -2,
                    userInfo: [NSLocalizedDescriptionKey: "单个文件超过标准 ZIP 4GB 限制"]
                )
            }

            let crc32Value = UInt32(truncatingIfNeeded: crc)
            let size32 = UInt32(truncatingIfNeeded: fileSize)
            let descriptor = buildDataDescriptor(crc32: crc32Value, size: size32)
            try await writeChunk(descriptor)
            offset += UInt64(descriptor.count)

            centralDirectory.append(
                CentralDirectoryEntry(
                    nameBytes: nameBytes,
                    crc32: crc32Value,
                    size: size32,
                    localHeaderOffset: localHeaderOffset,
                    dosTime: dosTime,
                    dosDate: dosDate,
                    externalAttributes: externalAttr
                )
            )
        }

        // Emit Central Directory and End of Central Directory record.
        let cdOffset = UInt32(truncatingIfNeeded: offset)
        var cdBuffer = Data()
        cdBuffer.reserveCapacity(centralDirectory.count * 80)

        for entry in centralDirectory {
            cdBuffer.append(buildCentralDirectoryHeader(entry))
        }
        cdBuffer.append(
            buildEndOfCentralDirectory(
                entryCount: UInt16(min(centralDirectory.count, Int(UInt16.max))),
                centralDirectorySize: UInt32(truncatingIfNeeded: cdBuffer.count),
                centralDirectoryOffset: cdOffset
            )
        )

        // Write central directory in 128 KB chunks if a folder has tens of thousands of files.
        var cursor = cdBuffer.startIndex
        while cursor < cdBuffer.endIndex {
            try Task.checkCancellation()
            let end = cdBuffer.index(cursor, offsetBy: chunkSize, limitedBy: cdBuffer.endIndex) ?? cdBuffer.endIndex
            try await writeChunk(Data(cdBuffer[cursor..<end]))
            cursor = end
        }
    }

    // MARK: - ZIP Binary Structures (Little-Endian)

    private static func buildLocalFileHeader(
        nameBytes: [UInt8],
        dosTime: UInt16,
        dosDate: UInt16
    ) -> Data {
        var data = Data(capacity: 30 + nameBytes.count)
        data.appendLE(UInt32(0x04034B50)) // Local file header signature
        data.appendLE(UInt16(20))         // Version needed (2.0)
        data.appendLE(UInt16(0x0808))     // Bit 3: data descriptor, Bit 11: UTF-8
        data.appendLE(UInt16(0))          // Compression method: 0 (Store)
        data.appendLE(dosTime)
        data.appendLE(dosDate)
        data.appendLE(UInt32(0))          // CRC-32 (in data descriptor)
        data.appendLE(UInt32(0))          // Compressed size (in data descriptor)
        data.appendLE(UInt32(0))          // Uncompressed size (in data descriptor)
        data.appendLE(UInt16(nameBytes.count))
        data.appendLE(UInt16(0))          // Extra field length
        data.append(contentsOf: nameBytes)
        return data
    }

    private static func buildDataDescriptor(crc32: UInt32, size: UInt32) -> Data {
        var data = Data(capacity: 16)
        data.appendLE(UInt32(0x08074B50)) // Data descriptor signature
        data.appendLE(crc32)
        data.appendLE(size)               // Compressed size (== uncompressed for Store)
        data.appendLE(size)               // Uncompressed size
        return data
    }

    private static func buildCentralDirectoryHeader(_ entry: CentralDirectoryEntry) -> Data {
        var data = Data(capacity: 46 + entry.nameBytes.count)
        data.appendLE(UInt32(0x02014B50)) // Central directory header signature
        data.appendLE(UInt16(0x0314))     // Version made by (Unix, 2.0)
        data.appendLE(UInt16(20))         // Version needed (2.0)
        data.appendLE(UInt16(0x0808))     // Bit 3: data descriptor, Bit 11: UTF-8
        data.appendLE(UInt16(0))          // Compression method: 0 (Store)
        data.appendLE(entry.dosTime)
        data.appendLE(entry.dosDate)
        data.appendLE(entry.crc32)
        data.appendLE(entry.size)         // Compressed size
        data.appendLE(entry.size)         // Uncompressed size
        data.appendLE(UInt16(entry.nameBytes.count))
        data.appendLE(UInt16(0))          // Extra field length
        data.appendLE(UInt16(0))          // File comment length
        data.appendLE(UInt16(0))          // Disk number start
        data.appendLE(UInt16(0))          // Internal file attributes
        data.appendLE(entry.externalAttributes)
        data.appendLE(entry.localHeaderOffset)
        data.append(contentsOf: entry.nameBytes)
        return data
    }

    private static func buildEndOfCentralDirectory(
        entryCount: UInt16,
        centralDirectorySize: UInt32,
        centralDirectoryOffset: UInt32
    ) -> Data {
        var data = Data(capacity: 22)
        data.appendLE(UInt32(0x06054B50)) // End of central directory signature
        data.appendLE(UInt16(0))          // Number of this disk
        data.appendLE(UInt16(0))          // Disk where central directory starts
        data.appendLE(entryCount)         // Entries on this disk
        data.appendLE(entryCount)         // Total entries
        data.appendLE(centralDirectorySize)
        data.appendLE(centralDirectoryOffset)
        data.appendLE(UInt16(0))          // Comment length
        return data
    }

    private static func dosDateTime(from date: Date) -> (time: UInt16, date: UInt16) {
        let calendar = Calendar(identifier: .gregorian)
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = max(1980, min(2107, components.year ?? 1980)) - 1980
        let month = max(1, min(12, components.month ?? 1))
        let day = max(1, min(31, components.day ?? 1))
        let hour = max(0, min(23, components.hour ?? 0))
        let minute = max(0, min(59, components.minute ?? 0))
        let second = max(0, min(59, components.second ?? 0)) / 2

        let dosTime = UInt16((hour << 11) | (minute << 5) | second)
        let dosDate = UInt16((year << 9) | (month << 5) | day)
        return (dosTime, dosDate)
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { bytes in
            append(contentsOf: bytes)
        }
    }
}
