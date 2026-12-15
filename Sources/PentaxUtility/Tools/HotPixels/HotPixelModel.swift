import Foundation
import ImageKit
import PTPKit

/// One saved hot pixel check. Kept on this Mac only, without the camera's
/// serial number; the body ID is a salted hash of it.
struct HotPixelRecord: Codable, Identifiable, Sendable, Equatable {
    var id: String { fileStem }
    var fileStem: String
    var date: Date
    var model: String
    var photoName: String
    var width: Int
    var height: Int
    var exposure: String?
    var iso: Int?
    var temperature: Int?
    /// Added in 0.9.0, so older checks don't have it.
    var shutterCount: Int?
    var sensitivity: String
    var threshold: Int
    var backgroundMean: Double
    var truncated: Bool
    var pixels: [HotPixel]
    /// Which body, from 0.9.6. nil on older checks and photos without a serial.
    var bodyID: String? = nil

    var summaryLine: String {
        var parts = ["\(pixels.count)\(truncated ? "+" : "") hot pixels"]
        if let exposure { parts.append(exposure) }
        if let iso { parts.append("ISO \(iso)") }
        if let temperature { parts.append("\(temperature) °C") }
        return parts.joined(separator: " · ")
    }
}

/// How the latest check compares with the one before it.
struct HotPixelComparison: Sendable, Equatable {
    var previousDate: Date
    var new: [HotPixel]
    var still: [HotPixel]
    var gone: [HotPixel]
}

/// Hot Pixel Check's state. CameraSession owns it, so a dark frame that
/// arrives while another tool is showing still gets measured.
@MainActor
final class HotPixelModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case waitingForCamera
        case measuring(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var latest: HotPixelRecord?
    @Published private(set) var comparison: HotPixelComparison?
    @Published private(set) var history: [HotPixelRecord] = []
    @Published private(set) var message: String?
    @Published private(set) var litWarning = false
    @Published var sensitivity: HotPixelFinder.Sensitivity {
        didSet { UserDefaults.standard.set(sensitivity.rawValue, forKey: "hotPixelSensitivity") }
    }

    weak var session: CameraSession?
    private var rawWait: Task<Void, Never>?
    private var work: Task<Void, Never>?

    init() {
        let stored = UserDefaults.standard.object(forKey: "hotPixelSensitivity") as? Int
        sensitivity = stored.flatMap { HotPixelFinder.Sensitivity(rawValue: $0) } ?? .medium
        loadHistory()
    }

    static let historyFolder: URL = {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support.appendingPathComponent("PentaxUtility/HotPixels", isDirectory: true)
    }()

    // MARK: Taking a dark frame

    func takeDarkFrame() {
        guard let session else { return }
        message = nil
        litWarning = false
        if session.takeSideShot(.darkFrame, autofocus: false) {
            phase = .waitingForCamera
        }
    }

    func cancelWaiting() {
        rawWait?.cancel()
        if phase == .waitingForCamera { phase = .idle }
    }

    /// A dark frame from the camera. With RAW+JPEG the RAW file is measured,
    /// since the camera's JPEG processing can hide or add bright pixels.
    func arrived(_ url: URL) {
        if ImageFormats.isRaw(url) {
            rawWait?.cancel()
            measure(url, fromCamera: true)
            return
        }
        rawWait?.cancel()
        rawWait = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled else { return }
            self?.measure(url, fromCamera: true)
        }
    }

    // MARK: Measuring

    /// Measures a dark frame from the camera, or one you drop or choose.
    func measure(_ url: URL, fromCamera: Bool = false) {
        work?.cancel()
        message = nil
        litWarning = false
        phase = .measuring(url.lastPathComponent)
        let sensitivity = self.sensitivity
        work = Task { @MainActor [weak self] in
            let outcome = await Task.detached(priority: .userInitiated) { () -> MeasureOutcome in
                HotPixelModel.measureFile(url, sensitivity: sensitivity)
            }.value
            guard let self, !Task.isCancelled else { return }
            self.finish(outcome, url: url)
        }
    }

    private struct MeasureOutcome: Sendable {
        var scan: HotPixelScan?
        var facts: PhotoFacts
        var error: String?
    }

    nonisolated private static func measureFile(_ url: URL, sensitivity: HotPixelFinder.Sensitivity) -> MeasureOutcome {
        let facts = PhotoPixels.facts(url)
        guard let image = PhotoPixels.image(url) else {
            return MeasureOutcome(scan: nil, facts: facts, error: "Couldn't open \(url.lastPathComponent) as a photo.")
        }
        guard let pixels = PhotoPixels.render(image) else {
            return MeasureOutcome(scan: nil, facts: facts, error: "Couldn't read the pixels of \(url.lastPathComponent).")
        }
        let scan = HotPixelFinder.scan(rgba: pixels.rgba, width: pixels.width, height: pixels.height, sensitivity: sensitivity)
        return MeasureOutcome(scan: scan, facts: facts, error: nil)
    }

    private func finish(_ outcome: MeasureOutcome, url: URL) {
        phase = .idle
        guard let scan = outcome.scan else {
            message = outcome.error ?? "Couldn't measure \(url.lastPathComponent)."
            return
        }
        let model = outcome.facts.model?.isEmpty == false ? outcome.facts.model! : "Unknown camera"
        let date = Date()
        let record = HotPixelRecord(fileStem: HotPixelModel.stem(for: date), date: date, model: model,
                                    photoName: url.lastPathComponent, width: scan.width, height: scan.height,
                                    exposure: outcome.facts.exposure, iso: outcome.facts.iso,
                                    temperature: outcome.facts.temperature, shutterCount: outcome.facts.shutterCount,
                                    sensitivity: sensitivity.title,
                                    threshold: scan.threshold, backgroundMean: scan.backgroundMean,
                                    truncated: scan.truncated, pixels: scan.pixels, bodyID: outcome.facts.bodyID)
        session?.bodies.note(record.bodyID, model: model)
        latest = record
        if scan.looksLit {
            // A lit photo would fill the history with false spots.
            litWarning = true
            comparison = nil
            session?.record("Hot pixel check: \(url.lastPathComponent) looks lit, not saved")
            return
        }
        let previous = history.first { sameBody($0, record) && $0.width == scan.width && $0.height == scan.height }
        if let previous {
            let result = HotPixelFinder.compare(scan.pixels, with: previous.pixels)
            comparison = HotPixelComparison(previousDate: previous.date, new: result.new, still: result.still, gone: result.gone)
        } else {
            comparison = nil
        }
        save(record)
        session?.record("Hot pixel check: \(record.summaryLine)")
    }

    /// Shows a saved check again, compared with the one before it.
    func show(_ record: HotPixelRecord) {
        latest = record
        litWarning = false
        message = nil
        if let index = history.firstIndex(of: record),
           let previous = history[(index + 1)...].first(where: {
               sameBody($0, record) && $0.width == record.width && $0.height == record.height
           }) {
            let result = HotPixelFinder.compare(record.pixels, with: previous.pixels)
            comparison = HotPixelComparison(previousDate: previous.date, new: result.new, still: result.still, gone: result.gone)
        } else {
            comparison = nil
        }
    }

    /// Whether two checks are of the same body: by body ID, and older checks
    /// by the body their model's older history goes with.
    private func sameBody(_ a: HotPixelRecord, _ b: HotPixelRecord) -> Bool {
        let directory = session?.bodies.directory ?? BodyDirectory()
        return directory.groupKey(model: a.model, bodyID: a.bodyID) == directory.groupKey(model: b.model, bodyID: b.bodyID)
    }

    /// The name to show for a check's camera.
    func cameraName(_ record: HotPixelRecord) -> String {
        session?.bodies.name(model: record.model, bodyID: record.bodyID) ?? HealthLog.displayName(record.model)
    }

    // MARK: History

    func delete(_ record: HotPixelRecord) {
        try? FileManager.default.removeItem(at: url(for: record))
        history.removeAll { $0 == record }
        if latest == record { latest = nil; comparison = nil }
    }

    private func save(_ record: HotPixelRecord) {
        let target = url(for: record)
        do {
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(record).write(to: target, options: .atomic)
            history.insert(record, at: 0)
        } catch {
            message = "Couldn't save this check: \(error.localizedDescription)"
        }
    }

    private func loadHistory() {
        let fm = FileManager.default
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var records: [HotPixelRecord] = []
        let folders = (try? fm.contentsOfDirectory(at: Self.historyFolder, includingPropertiesForKeys: nil)) ?? []
        for folder in folders {
            let files = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.pathExtension == "json" {
                if let data = try? Data(contentsOf: file), let record = try? decoder.decode(HotPixelRecord.self, from: data) {
                    records.append(record)
                }
            }
        }
        history = records.sorted { $0.date > $1.date }
    }

    private func url(for record: HotPixelRecord) -> URL {
        Self.historyFolder
            .appendingPathComponent(HotPixelModel.folderName(record.model), isDirectory: true)
            .appendingPathComponent(record.fileStem + ".json")
    }

    nonisolated static func folderName(_ model: String) -> String {
        let allowed = CharacterSet.alphanumerics
        let cleaned = model.unicodeScalars.map { allowed.contains($0) ? String($0) : "-" }.joined()
        let trimmed = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return trimmed.isEmpty ? "Unknown" : trimmed
    }

    nonisolated static func stem(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }
}
