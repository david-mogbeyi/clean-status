import Foundation

/// Where picked and converted files live. Cleared on every launch so old videos don't pile up.
enum TempStore {
    static var directory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("CleanStatus", isDirectory: true)
    }

    static func clear() {
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
}
