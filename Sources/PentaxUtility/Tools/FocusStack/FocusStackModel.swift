import AppKit
import Foundation
import ImageKit
import PTPKit
import UniformTypeIdentifiers

/// Focus Stacking's series: shots with the focus moved a set number of steps
/// between them, saved together in their own folder for a stacking app.
/// CameraSession owns it, so shots still arrive if you look at another tool.
@MainActor
final class FocusStackModel: ObservableObject {
    enum Direction: String, CaseIterable, Identifiable {
        case farther, nearer
        var id: String { rawValue }
        var title: String { self == .farther ? "Farther" : "Nearer" }
        var sign: Int { self == .farther ? 1 : -1 }
    }

    enum Phase: Equatable {
        case idle
        case shooting(shot: Int, of: Int)
        case finished
    }

    @Published private(set) var phase: Phase = .idle
    /// Gaps between shots moved since Mark Start (signed), while measuring
    /// the range. One gap is one press of a gap button: the same focus
    /// commands the series sends between shots.
    @Published private(set) var markedOffset: Int?
    @Published private(set) var folder: URL?
    @Published private(set) var files: [URL] = []
    @Published private(set) var message: String?
    @Published var stepSize: Int { didSet { save() } }
    @Published var shotCount: Int { didSet { save() } }
    @Published var direction: Direction { didSet { save() } }
    /// Seconds to wait after each focus move, for the lens and the camera to settle.
    @Published var settle: Double { didSet { save() } }
    @Published private(set) var stackApp: URL?

    weak var session: CameraSession?
    private var shotFiles = 0
    private var quiet: Task<Void, Never>?
    private var timeout: Task<Void, Never>?
    private var stopAfterShot = false
    /// Waits for the focus move and the settle time before the shot.
    private var shotTimer: Task<Void, Never>?
    /// Live view sharpness before this gap's move and after it.
    private var scoreBeforeMove: Double?
    private var scoreAfterMove: Double?
    /// What live view showed around each gap of this series.
    private var gapChecks: [FocusGapCheck] = []

    nonisolated static let stepRange = 2...60
    nonisolated static let shotRange = 2...300

    init() {
        let d = UserDefaults.standard
        stepSize = min(Self.stepRange.upperBound, max(Self.stepRange.lowerBound, d.object(forKey: "stackStepSize") as? Int ?? 12))
        shotCount = min(Self.shotRange.upperBound, max(2, d.object(forKey: "stackShotCount") as? Int ?? 15))
        direction = Direction(rawValue: d.string(forKey: "stackDirection") ?? "") ?? .farther
        settle = min(5, max(0, d.object(forKey: "stackSettle") as? Double ?? 1))
        if let path = d.string(forKey: "stackApp"), FileManager.default.fileExists(atPath: path) {
            stackApp = URL(fileURLWithPath: path)
        }
    }

    private func save() {
        let d = UserDefaults.standard
        d.set(stepSize, forKey: "stackStepSize")
        d.set(shotCount, forKey: "stackShotCount")
        d.set(direction.rawValue, forKey: "stackDirection")
        d.set(settle, forKey: "stackSettle")
    }

    var isShooting: Bool {
        if case .shooting = phase { return true }
        return false
    }

    /// Total focus steps the series covers.
    var span: Int { stepSize * (shotCount - 1) }

    // MARK: Moving focus and measuring the range

    /// Moves focus by whole gaps between shots, each sent as the very
    /// commands the series uses, so what you see in live view after one
    /// press is the move between two shots. Counted while measuring.
    func moveGaps(_ gaps: Int) {
        guard let session, !isShooting, gaps != 0 else { return }
        let sign = gaps > 0 ? 1 : -1
        let moves = (0..<abs(gaps)).flatMap { _ in FocusStackPlan.shotStep(stepSize, sign: sign) }
        session.send(moves.map { TetherCommand.focus(steps: $0) }, stopLiveView: false)
        if let offset = markedOffset { markedOffset = offset + gaps }
    }

    /// The smallest move the KP accepts (it refuses a single step), for
    /// setting where the series starts. Not used while measuring, since the
    /// series couldn't repeat it.
    nonisolated static let fineSteps = 3

    /// A fine move, for setting where the series starts. Not used while
    /// measuring, since the series couldn't repeat it.
    func nudge(_ steps: Int) {
        guard let session, !isShooting, markedOffset == nil, steps != 0 else { return }
        session.send(FocusStackPlan.moves(steps * Self.fineSteps).map { TetherCommand.focus(steps: $0) }, stopLiveView: false)
    }

    /// Starts counting gaps from here, the first end of the range.
    func markStart() {
        markedOffset = 0
        message = nil
    }

    func cancelMarking() {
        markedOffset = nil
    }

    /// The second end of the range: the series will run back from here to
    /// the first end, with as many shots as the step size needs.
    func markEnd() {
        guard let offset = markedOffset else { return }
        markedOffset = nil
        guard offset != 0 else {
            message = "Focus didn't move between the two marks. Use the gap buttons to move to the other end."
            return
        }
        direction = offset > 0 ? .nearer : .farther
        shotCount = min(Self.shotRange.upperBound, abs(offset) + 1)
        let way = direction == .nearer ? "moving nearer" : "moving farther"
        message = "The range is \(abs(offset)) gaps of \(stepSize) steps: \(shotCount) shots, \(way) from here."
    }

    // MARK: The series

    func start() {
        guard let session, !isShooting else { return }
        guard let folder = SeriesFolder.make(in: session.settings.folderURL, tool: "Focus Stacks") else {
            message = "Couldn't make a folder in the save folder. Check it in Tether."
            return
        }
        self.folder = folder
        files = []
        message = nil
        markedOffset = nil
        stopAfterShot = false
        gapChecks = []
        scoreBeforeMove = nil
        scoreAfterMove = nil
        session.clearSideShotFiles(.focusStack)
        let gap = FocusStackPlan.shotStep(stepSize, sign: direction.sign).map { String($0) }.joined(separator: ", ")
        session.record("Focus stack: \(shotCount) shots, \(stepSize) steps apart, \(direction.title.lowercased()), into \(folder.lastPathComponent). Each gap is the focus command(s) \(gap), after a take-up move to remove slack in the focus drive")
        take(0)
    }

    /// Stops after the shot that is on its way.
    func stop() {
        if isShooting { stopAfterShot = true }
    }

    private func take(_ index: Int) {
        guard let session else { return }
        phase = .shooting(shot: index + 1, of: shotCount)
        shotFiles = 0
        let moves: [Int]
        if index > 0 {
            moves = FocusStackPlan.shotStep(stepSize, sign: direction.sign)
            scoreBeforeMove = liveScore()
        } else {
            // Take up the slack first: a lens that last moved the other way
            // loses part of its first move to the play in its focus drive.
            moves = FocusStackPlan.takeUp(stepSize, sign: direction.sign)
            scoreBeforeMove = nil
        }
        scoreAfterMove = nil
        // The whole series is shot in live view, the only time the camera
        // moves the lens on command. The move goes first on its own, so
        // live view keeps running while the lens settles and the app can
        // see what the move did before the shot.
        let startsLive = !session.liveViewActive
        guard session.send(moves.map { TetherCommand.focus(steps: $0) }, stopLiveView: false, startLiveView: true) else {
            phase = files.isEmpty ? .idle : .finished
            return
        }
        let wait = (startsLive ? CameraSession.liveViewStartPause : 0) + Double(moves.count) * 0.3 + max(0.5, settle)
        shotTimer?.cancel()
        shotTimer = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard let self, !Task.isCancelled, self.isShooting else { return }
            self.shoot(index)
        }
    }

    private func shoot(_ index: Int) {
        guard let session else { return }
        if index > 0 { scoreAfterMove = liveScore() }
        guard session.send([.sideShot(.focusStack, autofocus: false)], stopLiveView: false, startLiveView: true) else {
            phase = files.isEmpty ? .idle : .finished
            return
        }
        timeout?.cancel()
        timeout = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 90_000_000_000)
            guard let self, !Task.isCancelled, self.isShooting, self.shotFiles == 0 else { return }
            self.message = "No photo arrived for shot \(index + 1). Check the camera and the memory card. The shots so far are kept."
            self.phase = self.files.isEmpty ? .idle : .finished
        }
    }

    /// Notes what live view showed around the gap before shot `shot`, now
    /// that the shot is in and live view is back.
    private func checkGap(shot: Int) {
        guard shot > 1, let before = scoreBeforeMove, let after = scoreAfterMove, let now = liveScore() else { return }
        let check = FocusGapCheck(beforeMove: before, afterMove: after, afterShot: now)
        gapChecks.append(check)
        let note = check.cameBack ? "went back after the shot" : (check.moveShowed ? "held through the shot" : "no visible change")
        session?.record("Focus stack gap \(shot - 1): live view sharpness \(Self.format(before)) before the move, \(Self.format(after)) after it, \(Self.format(now)) after the shot (\(note))")
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.2f", value)
    }

    /// Sharpness of the newest live view frame, for comparing frames of the
    /// same scene. Nil when live view has no frame.
    private func liveScore() -> Double? {
        guard let image = session?.liveView.frame else { return nil }
        return Self.sharpness(of: image)
    }

    nonisolated static func sharpness(of image: CGImage) -> Double? {
        let width = 320
        let height = max(3, image.height * width / max(1, image.width))
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        return Sharpness.score(luma: pixels, width: width, height: height)
    }

    /// A shot from the camera. With RAW+JPEG both files arrive; the next
    /// shot waits until the files have stopped coming.
    func arrived(_ url: URL) {
        guard let folder else { return }
        guard let moved = SeriesFolder.move(url, into: folder) else {
            message = "Couldn't move \(url.lastPathComponent) into the stack folder."
            return
        }
        files.append(moved)
        guard case .shooting(let shot, let total) = phase else { return }
        shotFiles += 1
        timeout?.cancel()
        quiet?.cancel()
        quiet = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.checkGap(shot: shot)
            if shot >= total || self.stopAfterShot {
                self.finish(stoppedEarly: shot < total)
            } else {
                self.take(shot)
            }
        }
    }

    private func finish(stoppedEarly: Bool) {
        phase = .finished
        stopAfterShot = false
        shotTimer?.cancel()
        var notes: [String] = []
        if stoppedEarly { notes.append("Stopped after \(shotsTaken) shots.") }
        let verdict = FocusGapCheck.verdict(gapChecks)
        switch verdict {
        case .cameBack:
            notes.append("Live view showed each focus move, but after most shots the picture went back to how it looked before the move. The camera seems to put the lens back, or refocus, when it shoots, so the shots may all be focused alike.")
        case .noVisibleMove:
            notes.append("Live view barely changed between shots, so each gap may be too small for this lens and distance. Try more steps between shots.")
        case .held, .unclear:
            break
        }
        message = notes.isEmpty ? nil : notes.joined(separator: " ")
        let shown = gapChecks.filter { $0.moveShowed }.count
        let back = gapChecks.filter { $0.cameBack }.count
        session?.record("Focus stack finished: \(files.count) files. Live view check: \(gapChecks.count) gaps measured, \(shown) changed the picture, \(back) went back after the shot (\(verdict))")
    }

    /// How many shots the series has, counting a RAW+JPEG pair once.
    var shotsTaken: Int {
        Set(files.map { ($0.lastPathComponent as NSString).deletingPathExtension }).count
    }

    /// Moves focus back to where the series started.
    func returnToStart() {
        guard let session, !isShooting else { return }
        let shots = shotsTaken
        guard shots > 1 else { return }
        let back = FocusStackPlan.back(stepSize, sign: direction.sign, gaps: shots - 1)
        session.send(back.map { TetherCommand.focus(steps: $0) }, stopLiveView: false)
    }

    // MARK: Handing the stack on

    /// RAW files when the series has them, otherwise JPEGs.
    var rawFiles: [URL] { files.filter { ImageFormats.isRaw($0) } }
    var jpegFiles: [URL] { files.filter { !ImageFormats.isRaw($0) } }

    func reveal() {
        if let first = files.first { SeriesFolder.reveal([first]) } else if let folder { SeriesFolder.reveal([folder]) }
    }

    func chooseApp() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.message = "Choose the app that merges your focus stacks, such as Helicon Focus, Zerene Stacker or Affinity Photo."
        if panel.runModal() == .OK, let url = panel.url {
            stackApp = url
            UserDefaults.standard.set(url.path, forKey: "stackApp")
        }
    }

    func open(raw: Bool) {
        let list = raw ? rawFiles : jpegFiles
        guard let app = stackApp, !list.isEmpty else { return }
        NSWorkspace.shared.open(list, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, error in
            guard let error else { return }
            let text = "Couldn't open the files: \(error.localizedDescription)"
            Task { @MainActor in self?.message = text }
        }
    }
}
