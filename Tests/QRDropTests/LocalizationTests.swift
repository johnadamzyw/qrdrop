import XCTest
@testable import QRDrop

final class LocalizationTests: XCTestCase {
    func testDetectSupportedLanguagesAndFallback() {
        XCTAssertEqual(AppLanguage.detect(from: ["zh-Hans-CN"]), .zhHans)
        XCTAssertEqual(AppLanguage.detect(from: ["zh-CN"]), .zhHans)
        XCTAssertEqual(AppLanguage.detect(from: ["zh-Hant-TW"]), .zhHant)
        XCTAssertEqual(AppLanguage.detect(from: ["zh-HK"]), .zhHant)
        XCTAssertEqual(AppLanguage.detect(from: ["zh-MO"]), .zhHant)
        XCTAssertEqual(AppLanguage.detect(from: ["en-US"]), .en)
        XCTAssertEqual(AppLanguage.detect(from: ["ja-JP"]), .ja)
        XCTAssertEqual(AppLanguage.detect(from: ["ko-KR"]), .ko)
        XCTAssertEqual(AppLanguage.detect(from: ["es-ES"]), .es)
        XCTAssertEqual(AppLanguage.detect(from: ["fr-FR"]), .fr)
        XCTAssertEqual(AppLanguage.detect(from: ["de-DE", "pt-BR"]), .en)
        XCTAssertEqual(AppLanguage.detect(from: ["de-DE", "ja-JP"]), .ja)
        XCTAssertEqual(AppLanguage.detect(from: []), .en)
    }

    func testRenderedHTMLTemplatesAcrossAllLanguages() {
        let original = L10n.current
        defer { L10n.current = original }

        let token = "AbCd1234"
        let singleItem = SharedItem.file(
            url: URL(fileURLWithPath: "/tmp/sample.pdf"),
            name: "sample.pdf",
            size: 1024
        )
        let folderItem = SharedItem.folder(
            url: URL(fileURLWithPath: "/tmp/folder"),
            name: "folder",
            files: [
                SharedFileEntry(relativePath: "a.txt", size: 12)
            ],
            totalSize: 12
        )

        for lang in AppLanguage.allCases {
            L10n.current = lang

            let singleHTML = LandingPageHTML.render(item: singleItem, token: token)
            XCTAssertTrue(singleHTML.contains("lang=\"\(lang.htmlLang)\""), "single lang \(lang)")
            XCTAssertTrue(singleHTML.contains("MicroMessenger"), "single WeChat \(lang)")
            XCTAssertTrue(singleHTML.contains("AlipayClient"), "single Alipay \(lang)")
            XCTAssertTrue(singleHTML.contains("/s/\(token)/status"), "single status polling \(lang)")
            XCTAssertFalse(singleHTML.contains("http://"), "single external http \(lang)")
            XCTAssertFalse(singleHTML.contains("https://"), "single external https \(lang)")

            let folderHTML = LandingPageHTML.render(item: folderItem, token: token)
            XCTAssertTrue(folderHTML.contains("lang=\"\(lang.htmlLang)\""), "folder lang \(lang)")
            XCTAssertTrue(folderHTML.contains("archive.zip"), "folder zip \(lang)")
            XCTAssertFalse(folderHTML.contains("http://"), "folder external http \(lang)")
            XCTAssertFalse(folderHTML.contains("https://"), "folder external https \(lang)")

            let uploadHTML = UploadPageHTML.render(token: token)
            XCTAssertTrue(uploadHTML.contains("lang=\"\(lang.htmlLang)\""), "upload lang \(lang)")
            XCTAssertTrue(uploadHTML.contains("MicroMessenger"), "upload WeChat \(lang)")
            XCTAssertTrue(uploadHTML.contains("AlipayClient"), "upload Alipay \(lang)")
            XCTAssertTrue(uploadHTML.contains("multiple"), "upload multiple \(lang)")
            XCTAssertTrue(uploadHTML.contains("XMLHttpRequest"), "upload XHR \(lang)")
            XCTAssertTrue(uploadHTML.contains("/s/\(token)/status"), "upload status polling \(lang)")
            XCTAssertFalse(uploadHTML.contains("http://"), "upload external http \(lang)")
            XCTAssertFalse(uploadHTML.contains("https://"), "upload external https \(lang)")
        }
    }

    func testFormatStringsAreSafeAcrossAllLanguages() {
        for lang in AppLanguage.allCases {
            XCTAssertFalse(L10n.format(.statusActiveSend, language: lang, 2).isEmpty)
            XCTAssertFalse(L10n.format(.statusActiveReceive, language: lang, 3).isEmpty)
            XCTAssertFalse(L10n.format(.resumeSend, language: lang, "demo.zip").isEmpty)
            XCTAssertFalse(L10n.format(.saveToPrefix, language: lang, "QRDrop").isEmpty)
            XCTAssertFalse(L10n.format(.sendRecordsTitle, language: lang, 1).isEmpty)
            XCTAssertFalse(L10n.format(.receiveRecordsTitle, language: lang, 4).isEmpty)
            XCTAssertFalse(L10n.format(.folderSummary, language: lang, 5, "12 MB").isEmpty)
            XCTAssertFalse(L10n.format(.dlFolderMeta, language: lang, 5, "12 MB").isEmpty)
        }
    }
}
