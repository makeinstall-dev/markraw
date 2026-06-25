// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Abstraction over the file operations the app performs, so callers (TabState,
/// AppState, future stores/services) can be unit-tested with an in-memory fake
/// instead of touching the real disk.
protocol FileSystemClient {
    func read(_ url: URL) throws -> String
    func readData(_ url: URL) throws -> Data
    func write(_ string: String, to url: URL) throws
    func writeData(_ data: Data, to url: URL) throws
    func fileExists(_ url: URL) -> Bool
    func createDirectory(_ url: URL) throws
}

/// Production implementation backed by `FileManager` / `String`.
struct LiveFileSystem: FileSystemClient {
    func read(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    func readData(_ url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    func write(_ string: String, to url: URL) throws {
        try string.write(to: url, atomically: true, encoding: .utf8)
    }

    func writeData(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }

    func fileExists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    func createDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    }
}

/// In-memory fake for tests. Paths are keyed by `url.path`.
final class InMemoryFileSystem: FileSystemClient {
    private var files: [String: String]
    private var dataFiles: [String: Data] = [:]
    private var directories: Set<String>

    init(files: [URL: String] = [:], directories: [URL] = [], dataFiles: [URL: Data] = [:]) {
        self.files = Dictionary(uniqueKeysWithValues: files.map { ($0.key.path, $0.value) })
        self.directories = Set(directories.map { $0.path })
        self.dataFiles = Dictionary(uniqueKeysWithValues: dataFiles.map { ($0.key.path, $0.value) })
    }

    func read(_ url: URL) throws -> String {
        guard let contents = files[url.path] else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        return contents
    }

    func readData(_ url: URL) throws -> Data {
        guard let data = dataFiles[url.path] else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        return data
    }

    func write(_ string: String, to url: URL) throws {
        files[url.path] = string
    }

    func writeData(_ data: Data, to url: URL) throws {
        dataFiles[url.path] = data
    }

    /// Test accessor for bytes written via `writeData`.
    func data(at url: URL) -> Data? {
        dataFiles[url.path]
    }

    func fileExists(_ url: URL) -> Bool {
        files[url.path] != nil || directories.contains(url.path)
    }

    func createDirectory(_ url: URL) throws {
        directories.insert(url.path)
    }
}
