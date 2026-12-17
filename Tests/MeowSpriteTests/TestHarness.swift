import Foundation

final class TestRunner {
    private(set) var passedCount = 0
    private(set) var failedCount = 0
    private var currentSuite = ""
    private var currentTestFailed = false

    func suite(_ name: String, _ block: () -> Void) {
        currentSuite = name
        print("\n=== Suite: \(name) ===")
        block()
    }

    func test(_ name: String, _ block: () throws -> Void) {
        currentTestFailed = false
        do {
            try block()
        } catch {
            fail("Unexpected error: \(error)")
        }
        if currentTestFailed {
            failedCount += 1
            print("  ❌ FAIL: [\(currentSuite)] \(name)")
        } else {
            passedCount += 1
            print("  ✅ PASS: \(name)")
        }
    }

    func fail(_ message: String, file: String = #fileID, line: Int = #line) {
        currentTestFailed = true
        print("     ↳ Assertion failed at \(file):\(line) — \(message)")
    }

    func assertTrue(_ condition: Bool, _ message: String = "", file: String = #fileID, line: Int = #line) {
        if !condition {
            fail(message.isEmpty ? "Expected true, got false" : message, file: file, line: line)
        }
    }

    func assertFalse(_ condition: Bool, _ message: String = "", file: String = #fileID, line: Int = #line) {
        if condition {
            fail(message.isEmpty ? "Expected false, got true" : message, file: file, line: line)
        }
    }

    func assertEqual<T: Equatable>(
        _ actual: T,
        _ expected: T,
        _ message: String = "",
        file: String = #fileID,
        line: Int = #line
    ) {
        if actual != expected {
            let prefix = message.isEmpty ? "" : "\(message) — "
            fail("\(prefix)Expected '\(expected)', got '\(actual)'", file: file, line: line)
        }
    }

    func assertNear(
        _ actual: Double,
        _ expected: Double,
        accuracy: Double = 0.001,
        _ message: String = "",
        file: String = #fileID,
        line: Int = #line
    ) {
        if abs(actual - expected) > accuracy {
            let prefix = message.isEmpty ? "" : "\(message) — "
            fail("\(prefix)Expected \(expected) ± \(accuracy), got \(actual)", file: file, line: line)
        }
    }

    func finishAndExit() -> Never {
        print("\n-----------------------------------------")
        print("MeowSpriteTests Summary: \(passedCount) passed, \(failedCount) failed")
        print("-----------------------------------------")
        exit(failedCount == 0 ? 0 : 1)
    }
}
