import Foundation
@testable import PTPKit

/// Collects engine log lines.
private final class LogBox: @unchecked Sendable {
    let lock = NSLock()
    var lines: [String] = []
    func add(_ s: String) { lock.sync { lines.append(s) } }
    var text: String { lock.sync { lines.joined(separator: "\n") } }
}

final class CameraInfoDatasetTests: XCTestCase {
    func testStorageInfo() throws {
        let info = try StorageInfo(id: 0x0001_0001, FakePentaxCamera.storageInfo())
        XCTAssertEqual(info.slot, 1)
        XCTAssertEqual(info.maxCapacity, 64_000_000_000)
        XCTAssertEqual(info.freeBytes, 20_000_000_000)
        XCTAssertEqual(info.freeImages, 1234)
        XCTAssertEqual(info.storageDescription, "SD1")
        XCTAssertFalse(info.isReadOnly)
        XCTAssertTrue(StorageInfo.hasMedia(0x0001_0001))
        XCTAssertFalse(StorageInfo.hasMedia(0x0002_0000))
        XCTAssertThrowsError(try StorageInfo(id: 1, [0, 0, 0]))
    }

    func testBatteryReading() throws {
        var w = ByteWriter()
        w.u16(0x5001); w.u16(0x0002); w.u8(0); w.u8(100); w.u8(72); w.u8(1); w.u8(0); w.u8(100); w.u8(1)
        let range = BatteryReading(try DevicePropDesc(w.bytes))
        XCTAssertEqual(range.current, 72)
        XCTAssertEqual(range.percent, 72)

        var e = ByteWriter()
        e.u16(0x5001); e.u16(0x0002); e.u8(0); e.u8(3); e.u8(2); e.u8(2)
        e.u16(4); [0, 1, 2, 3].forEach { e.u8($0) }
        let levels = BatteryReading(try DevicePropDesc(e.bytes))
        XCTAssertEqual(levels.maximum, 3)
        XCTAssertEqual(levels.percent, 67)

        XCTAssertNil(BatteryReading(current: 120, minimum: 0, maximum: 100).percent)
    }
}

final class CameraToolsEngineTests: XCTestCase {
    private let saveFolder = URL(fileURLWithPath: "/tmp/pentaxutility-test/save", isDirectory: true)
    private let sideFolder = URL(fileURLWithPath: "/tmp/pentaxutility-test/side", isDirectory: true)

    private func makeEngine(_ cam: FakePentaxCamera, events: EventBox, log: LogBox = LogBox()) -> TetherEngine {
        TetherEngine(transport: cam, usbProductID: 0x0179,
                     config: EngineConfig(folder: saveFolder, blockSize: 256 * 1024, pollInterval: 0.01, sideShotFolder: sideFolder),
                     writer: MemoryWriter(), log: { log.add($0) }, emit: { events.add($0) })
    }

    private func waitFor(_ timeout: TimeInterval = 5, _ condition: () -> Bool) async {
        let end = Date().addingTimeInterval(timeout)
        while !condition() && Date() < end { try? await Task.sleep(nanoseconds: 10_000_000) }
    }

    private func connected(_ events: EventBox) -> CameraSummary? {
        events.connected
    }

    func testFocusCheckShotStaysOutOfTheSaveFolder() async throws {
        let cam = FakePentaxCamera(fileSize: 300_000)
        let events = EventBox()
        let engine = makeEngine(cam, events: events)
        let task = Task { await engine.run() }
        await waitFor { connected(events) != nil }

        await engine.enqueue(.sideShot(.focusCheck, autofocus: false))
        await waitFor { events.sideShotSaved(.focusCheck) != nil }
        let check = events.sideShotSaved(.focusCheck)
        XCTAssertEqual(check?.url.deletingLastPathComponent().path, sideFolder.appendingPathComponent("FocusCheck").path)
        XCTAssertNil(events.photoSaved, "not counted as a photo")
        let capture: PTPOperation? = cam.lock.sync { cam.log.first { $0.code == PentaxOp.initiateCapture } }
        XCTAssertEqual(capture?.params, [0, 2, 0, 0, 0], "no autofocus for the focus check")

        // A normal shot straight after goes to the save folder, even with the same name.
        await engine.enqueue(.capture(autofocus: false))
        await waitFor { events.photoSaved != nil }
        let saved = events.photoSaved
        XCTAssertEqual(saved?.url.deletingLastPathComponent().path, saveFolder.path)

        await engine.stop()
        await task.value
    }

    func testDarkFrameAndFineTuneShotsGoToTheirOwnFolders() async throws {
        let cam = FakePentaxCamera(fileSize: 200_000)
        let events = EventBox()
        let engine = makeEngine(cam, events: events)
        let task = Task { await engine.run() }
        await waitFor { connected(events) != nil }

        await engine.enqueue(.sideShot(.darkFrame, autofocus: false))
        await waitFor { events.sideShotSaved(.darkFrame) != nil }
        let dark = events.sideShotSaved(.darkFrame)
        XCTAssertEqual(dark?.url.deletingLastPathComponent().path, sideFolder.appendingPathComponent("DarkFrame").path)

        await engine.enqueue(.sideShot(.fineTune, autofocus: true))
        await waitFor { events.sideShotSaved(.fineTune) != nil }
        let test = events.sideShotSaved(.fineTune)
        XCTAssertEqual(test?.url.deletingLastPathComponent().path, sideFolder.appendingPathComponent("FineTune").path)
        XCTAssertNil(events.photoSaved, "side shots aren't counted as photos")

        let captures: [PTPOperation] = cam.lock.sync { cam.log.filter { $0.code == PentaxOp.initiateCapture } }
        XCTAssertEqual(captures.count, 2)
        XCTAssertEqual(captures.first?.params, [0, 2, 0, 0, 0], "no autofocus with the cap on")
        XCTAssertEqual(captures.last?.params, [0, 3, 0, 0, 0], "autofocus, then the shot")

        await engine.stop()
        await task.value
    }

    func testStackAndLensShotsGoToTheirOwnFoldersAfterAPause() async throws {
        let cam = FakePentaxCamera(fileSize: 100_000)
        let events = EventBox()
        let engine = makeEngine(cam, events: events)
        let task = Task { await engine.run() }
        await waitFor { connected(events) != nil }

        let started = Date()
        await engine.enqueue(.pause(seconds: 0.4))
        await engine.enqueue(.sideShot(.focusStack, autofocus: false))
        await waitFor { events.sideShotSaved(.focusStack) != nil }
        XCTAssertTrue(Date().timeIntervalSince(started) >= 0.4, "the shot waits for the pause")
        let stack = events.sideShotSaved(.focusStack)
        XCTAssertEqual(stack?.url.deletingLastPathComponent().path, sideFolder.appendingPathComponent("FocusStack").path)

        await engine.enqueue(.sideShot(.lensTest, autofocus: true))
        await waitFor { events.sideShotSaved(.lensTest) != nil }
        let lens = events.sideShotSaved(.lensTest)
        XCTAssertEqual(lens?.url.deletingLastPathComponent().path, sideFolder.appendingPathComponent("LensTest").path)

        await engine.enqueue(.sideShot(.starFocus, autofocus: false))
        await waitFor { events.sideShotSaved(.starFocus) != nil }
        let star = events.sideShotSaved(.starFocus)
        XCTAssertEqual(star?.url.deletingLastPathComponent().path, sideFolder.appendingPathComponent("StarFocus").path)
        XCTAssertNil(events.photoSaved, "side shots aren't counted as photos")

        await engine.stop()
        await task.value
    }

    func testCameraInfoReport() async throws {
        let cam = FakePentaxCamera()
        let events = EventBox()
        let log = LogBox()
        let engine = makeEngine(cam, events: events, log: log)
        let task = Task { await engine.run() }
        await waitFor { connected(events) != nil }

        await engine.enqueue(.readCameraInfo)
        await waitFor { events.cameraInfo != nil }
        let report = events.cameraInfo
        XCTAssertEqual(report?.model, "PENTAX K-1")
        XCTAssertEqual(report?.firmware, "1.50")
        XCTAssertEqual(report?.knownModel?.name, "K-1")
        XCTAssertEqual(report?.battery?.percent, 72)
        XCTAssertEqual(report?.storages.count, 1)
        XCTAssertEqual(report?.storages.first?.freeImages, 1234)
        XCTAssertEqual(report?.emptySlots, 1)
        XCTAssertEqual(report?.storageReadable, true)

        await engine.stop()
        await task.value
        // The serial number and the card's own name stay out of the log.
        XCTAssertFalse(log.text.contains("1234567"))
        XCTAssertFalse(log.text.contains("OWNERS CARD"))
        XCTAssertFalse(String(describing: report).contains("1234567"))
        // Reading is read-only: nothing was set on the camera.
        XCTAssertFalse(cam.operations.contains(PTPCode.setDevicePropValue))
    }
}
