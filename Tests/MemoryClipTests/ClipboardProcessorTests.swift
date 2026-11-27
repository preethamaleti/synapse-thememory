import XCTest
@testable import MemoryClipCore

final class ClipboardProcessorTests: XCTestCase {
    let processor = ClipboardProcessor.shared

    func testURLDetection() {
        let (type1, host1) = processor.detectContentType(for: "https://github.com/apple/swift")
        XCTAssertEqual(type1, .url)
        XCTAssertEqual(host1, "github.com")

        let (type2, _) = processor.detectContentType(for: "http://localhost:3000/api")
        XCTAssertEqual(type2, .url)
    }

    func testEmailDetection() {
        let (type, _) = processor.detectContentType(for: "developer@example.com")
        XCTAssertEqual(type, .email)
    }

    func testIPDetection() {
        let (type, _) = processor.detectContentType(for: "192.168.1.1")
        XCTAssertEqual(type, .ip)
    }

    func testJSONDetection() {
        let jsonString = """
        {"name": "MemoryClip", "version": 1.0, "enabled": true}
        """
        let (type, _) = processor.detectContentType(for: jsonString)
        XCTAssertEqual(type, .json)
    }

    func testSQLDetection() {
        let sql = "SELECT id, name FROM users WHERE role = 'admin';"
        let (type, _) = processor.detectContentType(for: sql)
        XCTAssertEqual(type, .sql)
    }

    func testShellDetection() {
        let shell1 = "brew install swiftformat"
        let (type1, _) = processor.detectContentType(for: shell1)
        XCTAssertEqual(type1, .shell)

        let shell2 = "$ git status"
        let (type2, _) = processor.detectContentType(for: shell2)
        XCTAssertEqual(type2, .shell)
    }

    func testCodeDetection() {
        let swiftCode = """
        func calculateTotal(items: [Double]) -> Double {
            return items.reduce(0, +)
        }
        """
        let (type, subtype) = processor.detectContentType(for: swiftCode)
        XCTAssertEqual(type, .code)
        XCTAssertEqual(subtype, "Swift")
    }

    func testSensitiveDataDetection() {
        let detector = SensitiveDataDetector.shared

        // AWS Key
        XCTAssertTrue(detector.isSensitive(text: "AKIAIOSFODNN7EXAMPLE"))

        // Private Key
        XCTAssertTrue(detector.isSensitive(text: "-----BEGIN PRIVATE KEY-----\nMIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQC3\n-----END PRIVATE KEY-----"))

        // Generic API Key assignment
        XCTAssertTrue(detector.isSensitive(text: "api_key = 'sample_secret_key_1234567890abcdef'"))

        // Password field
        XCTAssertTrue(detector.isSensitive(text: "password: SuperSecretPassword123!"))

        // Normal text should not be flagged
        XCTAssertFalse(detector.isSensitive(text: "Just normal clipboard notes about architecture"))
        XCTAssertFalse(detector.isSensitive(text: "https://apple.com"))
    }

    func testHashConsistency() {
        let hash1 = processor.sha256("test text")
        let hash2 = processor.sha256("test text")
        let hash3 = processor.sha256("different text")

        XCTAssertEqual(hash1, hash2)
        XCTAssertNotEqual(hash1, hash3)
    }
}
