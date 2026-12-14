import XCTest
import PDFKit
@testable import SlidePilot

final class EmbeddedNotesTests: XCTestCase {
    func testRestoringEmbeddedNotesPreservesAudienceCrop() {
        let previous = DisplayController.getCurrentConfiguration()
        defer { DisplayController.load(configuration: previous) }

        var saved = previous
        saved.notesMode = .embedded
        saved.notesPosition = .right
        DisplayController.load(configuration: saved)

        XCTAssertEqual(DisplayController.notesMode, .embedded)
        XCTAssertEqual(DisplayController.notesPosition, .right)
    }

    func testVisibleAndHiddenNotesStayInPageOrder() throws {
        let document = PDFDocument()
        for index in 0..<3 {
            document.insert(PDFPage(), at: index)
        }
        let first = try XCTUnwrap(document.page(at: 0))
        let last = try XCTUnwrap(document.page(at: 2))
        let note = PDFAnnotation(bounds: CGRect(x: 20, y: 40, width: 10, height: 0), forType: .text, withProperties: nil)
        note.contents = "First page"
        first.addAnnotation(note)
        let label = PDFAnnotation(bounds: CGRect(x: 30, y: 20, width: 80, height: 30), forType: .freeText, withProperties: nil)
        label.contents = "Visible label"
        first.addAnnotation(label)
        for text in [" Opening\nsecond line\n", "  ", "Résumé", "Closing"] {
            let hidden = PDFAnnotation(bounds: .zero, forType: .text, withProperties: nil)
            hidden.shouldDisplay = false
            hidden.contents = text
            last.addAnnotation(hidden)
        }

        XCTAssertEqual(document.collectEmbeddedNotes(), [0: "First page", 2: "Opening\nsecond line\n\nRésumé\n\nClosing"])
        XCTAssertTrue(label.shouldDisplay)
        XCTAssertFalse(note.shouldDisplay)
    }

    func testAudienceRendersWithoutNoteIconAndSourceStillHasIt() throws {
        let document = PDFDocument()
        let page = PDFPage()
        page.setBounds(CGRect(x: 0, y: 0, width: 100, height: 100), for: .mediaBox)
        document.insert(page, at: 0)
        let note = PDFAnnotation(bounds: CGRect(x: 40, y: 40, width: 20, height: 20), forType: .text, withProperties: nil)
        note.contents = "Presenter only"
        page.addAnnotation(note)
        let source = try XCTUnwrap(document.dataRepresentation())
        let presentation = try XCTUnwrap(PDFDocument(data: source))
        let slide = try XCTUnwrap(presentation.page(at: 0))
        func pixels() throws -> Data {
            let context = try XCTUnwrap(CGContext(data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 400,
                                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            slide.draw(with: .mediaBox, to: context)
            return Data(bytes: try XCTUnwrap(context.data), count: 40000)
        }
        let original = try pixels()
        XCTAssertEqual(presentation.collectEmbeddedNotes()[0], "Presenter only")
        let audience = try pixels()
        slide.displaysAnnotations = false
        XCTAssertEqual(audience, try pixels())
        XCTAssertNotEqual(original, audience)
        XCTAssertTrue(try XCTUnwrap(PDFDocument(data: source)?.page(at: 0)?.annotations.first).shouldDisplay)
    }
}
