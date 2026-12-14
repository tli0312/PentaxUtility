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

    nonisolated static let stepRange = 1...40
    nonisolated static let shotRange = 2...300

    init() {
        let d = UserDefaults.standard
        stepSize = min(Self.stepRange.upperBound, max(1, d.object(forKey: "stackStepSize") as? Int ?? 3))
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

    /// One focus step, for setting where the series starts. Not used while
    /// measuring, since the series couldn't repeat it.
    func nudge(_ steps: Int) {
        guard let session, !isShooting, markedOffset == nil, steps != 0 else { return }
        session.send(FocusStackPlan.moves(steps).map { TetherCommand.focus(steps: $0) }, stopLiveView: false)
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
        var commands: [TetherCommand] = []
        if index > 0 {
            commands += FocusStackPlan.shotStep(stepSize, sign: direction.sign).map { TetherCommand.focus(steps: $0) }
        } else {
            // Take up the slack first: a lens that last moved the other way
            // loses part of its first move to the play in its focus drive.
            commands += FocusStackPlan.takeUp(stepSize, sign: direction.sign).map { TetherCommand.focus(steps: $0) }
        }
        commands.append(.pause(seconds: settle))
        commands.append(.sideShot(.focusStack, autofocus: false))
        // The whole series is shot in live view, the only time the camera
        // moves the lens on command.
        guard session.send(commands, stopLiveView: false, startLiveView: true) else {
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
        message = stoppedEarly ? "Stopped after \(shotsTaken) shots." : nil
        session?.record("Focus stack finished: \(files.count) files")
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
