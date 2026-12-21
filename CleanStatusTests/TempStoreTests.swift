import XCTest
@testable import CleanStatus

final class TempStoreTests: XCTestCase {
    func testClearRemovesOldFiles() throws {
        try FileManager.default.createDirectory(at: TempStore.directory, withIntermediateDirectories: true)
        let leftover = TempStore.directory.appendingPathComponent("old.mp4")
        try Data("x".utf8).write(to: leftover)

        TempStore.clear()

        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: TempStore.directory.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: TempStore.directory.path), [])
    }
}
