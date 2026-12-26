import Foundation

enum PathSecurityError: Error, Equatable, Sendable {
    case badRequest
    case forbidden
    case notFound
}

enum PathSecurity {
    /// Normalize a directory root URL so prefix comparisons use the real physical path.
    static func canonicalRootURL(_ rootURL: URL) -> URL {
        rootURL.standardizedFileURL.resolvingSymlinksInPath()
    }

    /// Resolve a user-supplied relative path against `rootURL`, rejecting traversal (`..`),
    /// absolute paths, backslashes, null bytes, and symlinks escaping outside `rootURL`.
    static func resolveFileURL(
        rootURL: URL,
        relativePath: String,
        fileManager: FileManager = .default
    ) -> Result<URL, PathSecurityError> {
        guard !relativePath.isEmpty else {
            return .failure(.badRequest)
        }

        // Reject null bytes and backslashes early.
        if relativePath.contains("\0") || relativePath.contains("\\") {
            return .failure(.forbidden)
        }

        // Reject absolute paths.
        if relativePath.hasPrefix("/") {
            return .failure(.forbidden)
        }

        let segments = relativePath.split(separator: "/", omittingEmptySubsequences: false)
        for segment in segments {
            if segment == ".." {
                return .failure(.forbidden)
            }
            if segment.isEmpty {
                return .failure(.badRequest)
            }
        }

        let canonicalRoot = canonicalRootURL(rootURL)
        let rootPrefix = canonicalRoot.path.hasSuffix("/")
            ? canonicalRoot.path
            : canonicalRoot.path + "/"

        // Build lexical candidate without escaping root before symlink resolution.
        var lexicalCandidate = canonicalRoot
        for segment in segments {
            lexicalCandidate.appendPathComponent(String(segment))
        }

        // Verify existence first (using lstat-aware path check so broken symlinks escaping
        // outside root still get caught as forbidden!).
        let lexicalPath = lexicalCandidate.path
        var linkStats = stat()
        let existsAsLinkOrFile = (lstat(lexicalPath, &linkStats) == 0)

        // If any path component inside root is a symlink (even dangling), verify its raw target
        // stays strictly within canonicalRoot because URL.resolvingSymlinksInPath() leaves
        // dangling symlinks unresolved on Darwin.
        if existsAsLinkOrFile && (linkStats.st_mode & S_IFMT) == S_IFLNK {
            if let destination = try? fileManager.destinationOfSymbolicLink(atPath: lexicalPath) {
                let targetURL: URL
                if destination.hasPrefix("/") {
                    targetURL = URL(fileURLWithPath: destination)
                } else {
                    targetURL = lexicalCandidate.deletingLastPathComponent().appendingPathComponent(destination)
                }
                let normalizedTarget = targetURL.standardizedFileURL.resolvingSymlinksInPath()
                if !normalizedTarget.path.hasPrefix(rootPrefix) {
                    return .failure(.forbidden)
                }
            } else {
                return .failure(.forbidden)
            }
        }

        let resolvedCandidate = lexicalCandidate.standardizedFileURL.resolvingSymlinksInPath()
        let resolvedPath = resolvedCandidate.path

        // Strict prefix boundary check on the resolved real path.
        guard resolvedPath.hasPrefix(rootPrefix) else {
            return .failure(.forbidden)
        }

        // Ensure target exists and is a regular file (not a directory).
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: resolvedPath, isDirectory: &isDirectory) else {
            return .failure(.notFound)
        }

        guard !isDirectory.boolValue else {
            return .failure(.forbidden)
        }

        return .success(resolvedCandidate)
    }

    /// Check whether a candidate URL is strictly inside `rootURL` after symlink resolution.
    static func isStrictlyInside(rootURL: URL, candidateURL: URL) -> Bool {
        let canonicalRoot = canonicalRootURL(rootURL)
        let rootPrefix = canonicalRoot.path.hasSuffix("/")
            ? canonicalRoot.path
            : canonicalRoot.path + "/"
        let resolvedCandidate = candidateURL.standardizedFileURL.resolvingSymlinksInPath()
        return resolvedCandidate.path.hasPrefix(rootPrefix)
    }
}
