import Foundation
import ToolKit

final class ShotFilesTests: XCTestCase {
    private func file(_ name: String) -> URL { URL(fileURLWithPath: "/tmp/StarFocus/" + name) }

    func testRawPlusJpegWaitsForBothHalves() {
        var shot = ShotFiles(expect: ShotFiles.expect(writingFormat: 2))
        XCTAssertEqual(shot.add(file("K1MG7755.JPG")), .waiting)
        XCTAssertEqual(shot.forMeasuring?.lastPathComponent, "K1MG7755.JPG")
        XCTAssertEqual(shot.add(file("K1MG7756.JPG")), .ignored, "another shot's file")
        XCTAssertEqual(shot.add(file("K1MG7755.DNG")), .complete)
        XCTAssertEqual(shot.forMeasuring?.lastPathComponent, "K1MG7755.JPG", "the JPEG is measured")
        XCTAssertEqual(shot.files.count, 2)
    }

    func testALateHalfOfTheLastShotIsPassedOver() {
        // What happened in 0.9.9: the DNG of one shot came after the sweep
        // had moved on, and was measured as the next shot.
        var first = ShotFiles(expect: .unknown)
        XCTAssertEqual(first.add(file("K1MG7755.JPG")), .waiting)
        var second = first.next(expect: .pair)
        XCTAssertEqual(second.add(file("K1MG7755.DNG")), .ignored)
        XCTAssertTrue(second.files.isEmpty)
        XCTAssertEqual(second.add(file("K1MG7756.JPG")), .waiting)
        XCTAssertEqual(second.add(file("k1mg7756.dng")), .complete, "names compare without case")
        var third = second.next(expect: .one)
        XCTAssertEqual(third.add(file("K1MG7755.DNG")), .ignored, "still passed over two shots later")
        XCTAssertEqual(third.add(file("K1MG7757.DNG")), .complete)
        XCTAssertEqual(third.forMeasuring?.lastPathComponent, "K1MG7757.DNG")
    }

    func testOneFileFormats() {
        XCTAssertEqual(ShotFiles.expect(writingFormat: 0), .one)
        XCTAssertEqual(ShotFiles.expect(writingFormat: 1), .one)
        XCTAssertEqual(ShotFiles.expect(writingFormat: 2), .pair)
        XCTAssertEqual(ShotFiles.expect(writingFormat: nil), .unknown)
        XCTAssertEqual(ShotFiles.expect(writingFormat: 7), .unknown)
        var jpeg = ShotFiles(expect: .one)
        XCTAssertEqual(jpeg.add(file("IMGP0001.JPG")), .complete)
        var unknown = ShotFiles(expect: .unknown)
        XCTAssertEqual(unknown.add(file("IMGP0002.DNG")), .waiting)
        XCTAssertEqual(unknown.add(file("IMGP0002.JPG")), .complete)
    }
}
