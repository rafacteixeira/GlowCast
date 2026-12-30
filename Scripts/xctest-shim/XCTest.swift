// Minimal stand-in for XCTest, which only full Xcode includes. Used by Scripts/test.sh.
// Covers just what these tests use; add to it when a test needs another assertion.
@_exported import Foundation

nonisolated(unsafe) public var failures = 0
nonisolated(unsafe) public var checks = 0

open class XCTestCase { public init() {} }

private func record(_ ok: Bool, _ what: String, _ message: String, _ file: StaticString, _ line: UInt) {
    checks += 1
    if !ok { failures += 1; print("\(file):\(line): FAILED: \(what) \(message)") }
}
public func XCTAssertEqual<T: Equatable>(_ a: T, _ b: T, _ m: String = "", file: StaticString = #filePath, line: UInt = #line) {
    record(a == b, "\(a) is not equal to \(b)", m, file, line)
}
public func XCTAssertNotEqual<T: Equatable>(_ a: T, _ b: T, _ m: String = "", file: StaticString = #filePath, line: UInt = #line) {
    record(a != b, "both are \(a)", m, file, line)
}
public func XCTAssertTrue(_ a: Bool, _ m: String = "", file: StaticString = #filePath, line: UInt = #line) {
    record(a, "not true", m, file, line)
}
public func XCTAssertFalse(_ a: Bool, _ m: String = "", file: StaticString = #filePath, line: UInt = #line) {
    record(!a, "not false", m, file, line)
}
public func XCTAssertNil<T>(_ a: T?, _ m: String = "", file: StaticString = #filePath, line: UInt = #line) {
    record(a == nil, "not nil", m, file, line)
}
public func XCTAssertGreaterThanOrEqual<T: Comparable>(_ a: T, _ b: T, _ m: String = "", file: StaticString = #filePath, line: UInt = #line) {
    record(a >= b, "\(a) is less than \(b)", m, file, line)
}
