import Foundation
import XCTest
@testable import QRDrop

final class ContentDispositionTests: XCTestCase {
    func testASCIIFilenameFormat() {
        let header = ContentDisposition.attachmentHeader(for: "report.pdf")
        XCTAssertEqual(header, "attachment; filename=\"download\"; filename*=UTF-8''report.pdf")
    }

    func testChineseFilenameEncoding() {
        let filename = "测试报告-2026.pdf"
        let header = ContentDisposition.attachmentHeader(for: filename)
        XCTAssertTrue(header.hasPrefix("attachment; filename=\"download\"; filename*=UTF-8''"))

        let encodedPart = String(header.dropFirst("attachment; filename=\"download\"; filename*=UTF-8''".count))
        XCTAssertEqual(encodedPart.removingPercentEncoding, filename)
        XCTAssertFalse(encodedPart.contains("测"))
        XCTAssertFalse(encodedPart.contains("报"))
    }

    func testSpacesAndSpecialCharactersEncoding() {
        let filename = "my file (v1); 100% \"final\" & 'ok'+中文😀.txt"
        let header = ContentDisposition.attachmentHeader(for: filename)
        let prefix = "attachment; filename=\"download\"; filename*=UTF-8''"
        XCTAssertTrue(header.hasPrefix(prefix))

        let encoded = String(header.dropFirst(prefix.count))
        XCTAssertFalse(encoded.contains(" "))
        XCTAssertFalse(encoded.contains("\""))
        XCTAssertFalse(encoded.contains(";"))
        XCTAssertFalse(encoded.contains("("))
        XCTAssertFalse(encoded.contains(")"))
        XCTAssertFalse(encoded.contains("'"))
        XCTAssertTrue(encoded.contains("%20"))
        XCTAssertTrue(encoded.contains("%25"))
        XCTAssertTrue(encoded.contains("%22"))
        XCTAssertTrue(encoded.contains("%3B"))
        XCTAssertEqual(encoded.removingPercentEncoding, filename)
    }

    func testHeaderContainsFallbackDownloadName() {
        let header = ContentDisposition.attachmentHeader(for: "任意文件名.zip")
        XCTAssertTrue(header.contains("filename=\"download\""))
        XCTAssertTrue(header.contains("filename*=UTF-8''"))
    }
}
