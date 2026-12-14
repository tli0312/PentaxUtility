import AppKit
import CoreGraphics
import Foundation
import ImageKit
import PTPKit
import UniformTypeIdentifiers

/// One zone of one shot.
struct LensZoneResult: Identifiable, Sendable {
    var id: LensZone { zone }
    let zone: LensZone
    /// Where the zone is, as fractions of the picture from the top left.
    let rect: CGRect
    /// MTF50 in line pairs per picture height, from an edge running up and
    /// down and from one running across.
    let vertical: Double?
    let horizontal: Double?
    /// Linear brightness of the white paper, 0 to 1, for light falloff.
    let brightness: Double

    var sharpness: Double? {
        let values = [vertical, horizontal].compactMap { $0 }
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}

/// One measured shot.
struct LensShotResult: Identifiable, Sendable {
    let id = UUID()
    let url: URL
    let aperture: String?
    let fNumber: Double?
    let lens: String?
    let focalLength: Double?
    let pictureHeight: Int
    let zones: [LensZoneResult]

    var name: String { url.lastPathComponent }
    var label: String { aperture ?? (url.lastPathComponent as NSString).deletingPathExtension }

    func sharpness(_ ring: LensZone.Ring) -> Double? {
        let values = zones.filter { $0.zone.ring == ring }.compactMap { $0.sharpness }
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    /// How many stops darker the ring is than the centre.
    func falloff(_ ring: LensZone.Ring) -> Double? {
        guard ring != .centre, let centre = zones.first(where: { $0.zone == .centre })?.brightness else { return nil }
        let values = zones.filter { $0.zone.ring == ring }.map { $0.brightness }
        guard !values.isEmpty else { return nil }
        return LensZone.falloff(centre: centre, value: values.reduce(0, +) / Double(values.count))
    }
}

/// Lens Test's series and results. CameraSession owns it, so shots that
/// arrive while another tool is showing are still measured.
@MainActor
final class LensTestModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case shooting(shot: Int, of: Int, aperture: String)
        case measuring(String)
    }

    enum Focus: String, CaseIterable, Identifiable {
        case firstShot, everyShot, off
        var id: String { rawValue }
        var title: String {
            switch self {
            case .firstShot: return "First shot"
            case .everyShot: return "Every shot"
            case .off: return "Off"
            }
        }
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var results: [LensShotResult] = []
    @Published private(set) var preview: CGImage?
    @Published private(set) var shown: LensShotResult?
    @Published private(set) var message: String?
    @Published private(set) var folder: URL?
    @Published var selected: Set<Int64> = []
    @Published var focus: Focus {
        didSet { UserDefaults.standard.set(focus.rawValue, forKey: "lensTestFocus") }
    }

    weak var session: CameraSession?
    private var plan: [(value: Int64, label: String)] = []
    private var index = 0
    private var restoreValue: Int64?
    private var pending: [URL] = []
    private var quiet: Task<Void, Never>?
    private var timeout: Task<Void, Never>?
    private var stopAfterShot = false
    private var measureQueue: [(URL, String?)] = []
    private var measuring = false

    /// The share of the picture's longer edge each zone covers.
    nonisolated static let zoneFraction: CGFloat = 0.12

    init() {
        focus = Focus(rawValue: UserDefaults.standard.string(forKey: "lensTestFocus") ?? "") ?? .firstShot
    }

    var isShooting: Bool {
        if case .shooting = phase { return true }
        return false
    }

    var apertureControl: ExposureControl? {
        session?.controls.first { $0.kind == .aperture }
    }

    /// Wide open and each full stop, as a starting choice.
    func suggestApertures() {
        guard let control = apertureControl, !control.allowed.isEmpty else { return }
        let stops: Set<String> = ["1.4", "2", "2.0", "2.8", "4", "4.0", "5.6", "8", "8.0", "11", "16", "22"]
        var pick: Set<Int64> = [control.allowed[0]]
        for (value, label) in zip(control.allowed, control.labels) {
            let number = label.replacingOccurrences(of: "f/", with: "").replacingOccurrences(of: "F", with: "")
                .trimmingCharacters(in: .whitespaces)
            if stops.contains(number) { pick.insert(value) }
        }
        selected = pick
    }

    // MARK: The series

    func start() {
        guard let session, !isShooting else { return }
        guard let control = apertureControl, control.changeable, !control.allowed.isEmpty else {
            message = "The camera doesn't offer aperture changes. Set the lens to its A position, or test one aperture at a time with your own shots."
            return
        }
        plan = zip(control.allowed, control.labels).filter { selected.contains($0.0) }.map { (value: $0.0, label: $0.1) }
        guard !plan.isEmpty else {
            message = "Choose at least one aperture."
            return
        }
        guard let folder = SeriesFolder.make(in: session.settings.folderURL, tool: "Lens Tests") else {
            message = "Couldn't make a folder in the save folder. Check it in Tether."
            return
        }
        self.folder = folder
        message = nil
        restoreValue = control.current
        stopAfterShot = false
        index = 0
        session.clearSideShotFiles(.lensTest)
        session.record("Lens test: \(plan.map { $0.label }.joined(separator: " ")) into \(folder.lastPathComponent)")
        take()
    }

    func stop() {
        if isShooting { stopAfterShot = true }
    }

    private func take() {
        guard let session, let control = apertureControl, index < plan.count else {
            finish()
            return
        }
        let step = plan[index]
        phase = .shooting(shot: index + 1, of: plan.count, aperture: step.label)
        pending = []
        let autofocus = focus == .everyShot || (focus == .firstShot && index == 0)
        let commands: [TetherCommand] = [.setProperty(code: control.code, value: step.value),
                                         .pause(seconds: 1),
                                         .sideShot(.lensTest, autofocus: autofocus)]
        guard session.send(commands) else {
            phase = .idle
            return
        }
        timeout?.cancel()
        timeout = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 90_000_000_000)
            guard let self, !Task.isCancelled, self.isShooting, self.pending.isEmpty else { return }
            self.message = "No photo arrived at \(step.label). Check the camera can focus and the card has room. The shots so far are kept."
            self.finish()
        }
    }

    func arrived(_ url: URL) {
        guard let folder, let moved = SeriesFolder.move(url, into: folder) else { return }
        guard isShooting else { return }
        pending.append(moved)
        timeout?.cancel()
        quiet?.cancel()
        quiet = Task { @MainActor [weak self] in
            // With RAW+JPEG both files come; wait until they stop, then
            // measure the RAW file.
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard let self, !Task.isCancelled else { return }
            let file = self.pending.first(where: { ImageFormats.isRaw($0) }) ?? self.pending.first
            if let file { self.enqueueMeasure(file, aperture: self.plan[self.index].label) }
            self.index += 1
            if self.stopAfterShot || self.index >= self.plan.count {
                self.finish()
            } else {
                self.take()
            }
        }
    }

    private func finish() {
        timeout?.cancel()
        if isShooting { phase = .idle }
        if let restoreValue, let control = apertureControl {
            session?.send([.setProperty(code: control.code, value: restoreValue)], stopLiveView: false)
        }
        restoreValue = nil
        stopAfterShot = false
    }

    // MARK: Measuring

    /// Measures photos you drop or choose; the aperture comes from each file.
    func measure(_ urls: [URL]) {
        for url in urls where ImageFormats.isCandidate(url) { enqueueMeasure(url, aperture: nil) }
    }

    private func enqueueMeasure(_ url: URL, aperture: String?) {
        measureQueue.append((url, aperture))
        if !measuring { measureNext() }
    }

    private func measureNext() {
        guard !measureQueue.isEmpty else {
            measuring = false
            if case .measuring = phase { phase = .idle }
            return
        }
        measuring = true
        let (url, aperture) = measureQueue.removeFirst()
        if !isShooting { phase = .measuring(url.lastPathComponent) }
        Task { @MainActor [weak self] in
            let outcome = await Task.detached(priority: .userInitiated) { () -> MeasureOutcome in
                LensTestModel.measureFile(url, aperture: aperture)
            }.value
            guard let self else { return }
            if let result = outcome.result {
                self.results.append(result)
                self.shown = result
                self.preview = outcome.preview
                let found = result.zones.filter { $0.sharpness != nil }.count
                if found < result.zones.count {
                    self.message = "\(result.name): no clean edge found in \(result.zones.count - found) of 9 places. Fill the frame with the chart, square to the camera."
                }
            } else if let error = outcome.error {
                self.message = error
            }
            self.measureNext()
        }
    }

    private struct MeasureOutcome: @unchecked Sendable {
        var result: LensShotResult?
        var preview: CGImage?
        var error: String?
    }

    nonisolated private static func measureFile(_ url: URL, aperture: String?) -> MeasureOutcome {
        let facts = PhotoPixels.facts(url)
        guard let image = PhotoPixels.image(url) else {
            return MeasureOutcome(result: nil, preview: nil, error: "Couldn't open \(url.lastPathComponent) as a photo.")
        }
        let extent = image.extent
        let longEdge = Int(max(extent.width, extent.height))
        let height = Int(min(extent.width, extent.height))
        let window = max(32, min(96, longEdge / 100))
        var zones: [LensZoneResult] = []
        for zone in LensZone.allCases {
            let point = CGPoint(x: zone.point.x, y: zone.point.y)
            let rect = PhotoPixels.patch(around: point, in: extent, fraction: zoneFraction)
            guard let pixels = PhotoPixels.render(image, crop: rect) else { continue }
            let luma = SlantedEdge.linearLuma(rgba: pixels.rgba, width: pixels.width, height: pixels.height)
            let edges = SlantedEdge.bestEdges(luma, width: pixels.width, height: pixels.height, size: window)
            // The paper's brightness, not the squares': the level that a tenth
            // of the zone is brighter than.
            let brightness = luma.isEmpty ? 0 : Double(luma.sorted()[min(luma.count - 1, luma.count * 9 / 10)])
            zones.append(LensZoneResult(zone: zone, rect: rect,
                                        vertical: edges.vertical.map { $0.mtf50 * Double(height) },
                                        horizontal: edges.horizontal.map { $0.mtf50 * Double(height) },
                                        brightness: brightness))
        }
        guard !zones.isEmpty else {
            return MeasureOutcome(result: nil, preview: nil, error: "Couldn't read the pixels of \(url.lastPathComponent).")
        }
        let result = LensShotResult(url: url, aperture: aperture ?? facts.apertureLabel, fNumber: facts.fNumber,
                                    lens: facts.lens, focalLength: facts.focalLength, pictureHeight: height, zones: zones)
        return MeasureOutcome(result: result, preview: PhotoPixels.preview(url, maxPixelSize: 1400), error: nil)
    }

    // MARK: Results

    func show(_ result: LensShotResult) {
        shown = result
        let url = result.url
        Task { @MainActor [weak self] in
            let image = await Task.detached(priority: .userInitiated) { () -> SendableBox<CGImage?> in
                SendableBox(PhotoPixels.preview(url, maxPixelSize: 1400))
            }.value
            guard let self, self.shown?.id == result.id else { return }
            self.preview = image.value
        }
    }

    func clear() {
        results = []
        shown = nil
        preview = nil
        message = nil
    }

    func revealFolder() {
        if let folder { SeriesFolder.reveal([folder]) }
    }

    nonisolated static func csv(_ results: [LensShotResult]) -> String {
        func number(_ v: Double?, _ format: String) -> String { v.map { String(format: format, $0) } ?? "" }
        var lines = ["file,aperture,lens,focal length,centre lp/ph,middle lp/ph,corner lp/ph,middle falloff EV,corner falloff EV"]
        for r in results {
            let lens = (r.lens ?? "").replacingOccurrences(of: ",", with: " ")
            lines.append([r.name, r.aperture ?? "", lens, number(r.focalLength, "%.0f"),
                          number(r.sharpness(.centre), "%.0f"), number(r.sharpness(.middle), "%.0f"),
                          number(r.sharpness(.corner), "%.0f"), number(r.falloff(.middle), "%.2f"),
                          number(r.falloff(.corner), "%.2f")].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    func exportCSV() {
        guard !results.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "Lens test.csv"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try Self.csv(results).write(to: url, atomically: true, encoding: .utf8)
            } catch {
                message = "Couldn't save \(url.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }

    func saveChart() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "Slanted edge chart.pdf"
        if panel.runModal() == .OK, let url = panel.url {
            if !LensChart.writePDF(to: url) { message = "Couldn't save the chart." }
        }
    }
}

/// A printable chart of black squares turned a few degrees, so every part of
/// the frame has edges leaning the right amount.
enum LensChart {
    static func writePDF(to url: URL) -> Bool {
        var page = CGRect(x: 0, y: 0, width: 792, height: 612) // US Letter, landscape; fits A4 too
        guard let context = CGContext(url as CFURL, mediaBox: &page, nil) else { return false }
        context.beginPDFPage(nil)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(page)
        let columns = 8, rows = 6
        let margin: CGFloat = 30
        let cellW = (page.width - 2 * margin) / CGFloat(columns)
        let cellH = (page.height - 2 * margin - 14) / CGFloat(rows)
        let side = min(cellW, cellH) * 0.58
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        for row in 0..<rows {
            for column in 0..<columns {
                let cx = margin + (CGFloat(column) + 0.5) * cellW
                let cy = margin + 14 + (CGFloat(row) + 0.5) * cellH
                context.saveGState()
                context.translateBy(x: cx, y: cy)
                context.rotate(by: 5 * .pi / 180)
                context.fill(CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
                context.restoreGState()
            }
        }
        let note = "PentaxUtility slanted-edge chart. Print at 100% on matte paper, mount flat, and fill the frame with it, square to the camera." as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 8), .foregroundColor: NSColor.gray]
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        note.draw(at: CGPoint(x: margin, y: 12), withAttributes: attributes)
        NSGraphicsContext.restoreGraphicsState()
        context.endPDFPage()
        context.closePDF()
        return true
    }
}
