import XCTest
import PDFKit
@testable import SlidePilot

final class NotesSplitTests: XCTestCase {
    func testNotesSizeInput() {
        XCTAssertEqual(DisplayController.parseNotesFraction("1/3"), 1.0 / 3.0)
        XCTAssertEqual(DisplayController.parseNotesFraction(" 30% "), 0.3)
        XCTAssertEqual(DisplayController.parseNotesFraction("62,5 %"), 0.625)
        XCTAssertEqual(DisplayController.parseNotesFraction("50"), 0.5)
        for invalid in ["", "0", "100%", "101", "1/0", "2/2", "-1/3", "1/2/3", "NaN"] {
            XCTAssertNil(DisplayController.parseNotesFraction(invalid), invalid)
        }
    }

    func testNotesEdgesOnRotatedPages() {
        let page = PDFPage()
        let box = CGRect(x: 10, y: 20, width: 400, height: 200)
        page.setBounds(box, for: .mediaBox)
        let edges: [CGRectEdge] = [.maxXEdge, .maxYEdge, .minXEdge, .minYEdge]
        let expected = [CGRect(x: 310, y: 20, width: 100, height: 200),
                        CGRect(x: 10, y: 170, width: 400, height: 50),
                        CGRect(x: 10, y: 20, width: 100, height: 200),
                        CGRect(x: 10, y: 20, width: 400, height: 50)]
        for turns in 0..<4 {
            page.rotation = turns * 90
            for (index, edge) in edges.enumerated() {
                let notes = PDFPageView.DisplayMode.split(notesEdge: edge, fraction: 0.25, section: .notes)
                let slide = PDFPageView.DisplayMode.split(notesEdge: edge, fraction: 0.25, section: .presentation)
                let crop = notes.getBounds(for: page)
                let rest = slide.getBounds(for: page)
                XCTAssertEqual(crop, expected[(index + turns) % 4])
                XCTAssertEqual(crop.union(rest), box)
                XCTAssertTrue(crop.intersection(rest).isEmpty)
                let point = page.pointFromRelativeInSection(for: CGPoint(x: 0.5, y: 0.5), displayMode: notes)
                XCTAssertEqual(point, CGPoint(x: crop.midX, y: crop.midY))
            }
        }
    }

    func testUnequalSplitRendersBothImagesWithoutChangingPage() throws {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 300, height: 100)
        let context = CGContext(consumer: CGDataConsumer(data: data)!, mediaBox: &box, nil)!
        context.beginPDFPage(nil)
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 200, y: 0, width: 100, height: 100))
        context.endPDFPage()
        context.closePDF()
        let document = try XCTUnwrap(PDFDocument(data: data as Data))
        let page = try XCTUnwrap(document.page(at: 0))
        let cache = RenderCache()
        func image(_ section: PDFPageView.DisplayMode.Section, _ fraction: CGFloat) throws -> NSImage {
            let mode = PDFPageView.DisplayMode.split(notesEdge: .maxXEdge, fraction: fraction, section: section)
            return try XCTUnwrap(cache.getPage(at: 0, for: document, mode: mode, priority: .normal))
        }
        let half = try image(.presentation, 0.5)
        let slide = try image(.presentation, 1.0 / 3)
        let notes = try image(.notes, 1.0 / 3)
        XCTAssertEqual(half.size.width, 150)
        XCTAssertEqual(slide.size, CGSize(width: 200, height: 100))
        XCTAssertEqual(notes.size, CGSize(width: 100, height: 100))
        for (image, white) in [(notes, false), (slide, true)] {
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data: XCTUnwrap(image.tiffRepresentation)))
            for x in [2, bitmap.pixelsWide - 3] {
                let color = try XCTUnwrap(bitmap.colorAt(x: x, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.deviceGray))
                XCTAssertEqual(color.whiteComponent, white ? 1 : 0, accuracy: 0.01)
            }
        }
        XCTAssertEqual(page.bounds(for: .cropBox), box)
    }
}
