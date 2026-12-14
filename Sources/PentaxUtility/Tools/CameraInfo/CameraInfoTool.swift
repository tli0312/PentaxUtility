import AppKit
import ImageKit
import PTPKit
import SwiftUI
import UniformTypeIdentifiers

/// Model, firmware, battery and memory cards from the camera, and the shutter
/// count and temperature from a photo. The serial number is never shown.
struct CameraInfoTool: View {
    @ObservedObject var session: CameraSession
    @ObservedObject var settings: AppSettings
    @StateObject private var photo = PhotoInfoModel()
    @State private var dropTargeted = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CameraHeader(session: session) {
                    if session.camera != nil {
                        Button {
                            session.readCameraInfo()
                        } label: {
                            Label("Read Again", systemImage: "arrow.clockwise")
                        }
                        .disabled(session.readingCameraInfo)
                    }
                }
                ProblemBanner(session: session)
                cameraSection
                if session.isTethered, session.conditions != nil { settingsSection }
                photoSection
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .onAppear {
            if session.camera != nil { session.readCameraInfo() }
            photo.loadNewest(in: settings.folderURL)
        }
        .onChange(of: session.camera) { _, camera in
            if camera != nil { session.readCameraInfo() }
        }
        .onChange(of: session.recentPhotos.first?.id) { _, _ in
            photo.loadNewest(in: settings.folderURL)
        }
        .onChange(of: settings.folderPath) { _, _ in
            photo.loadNewest(in: settings.folderURL, force: true)
        }
    }

    // MARK: Camera

    @ViewBuilder private var cameraSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Camera").font(.headline)
            if session.camera == nil {
                Text("Connect a camera by USB to read it here. The photo section below works without a camera.")
                    .foregroundStyle(.secondary)
            } else if let info = session.cameraInfo {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    row("Model", info.model.isEmpty ? session.camera?.displayName ?? "–" : info.model)
                    row("Firmware", info.firmware.isEmpty ? "–" : info.firmware)
                    row("Control mode", controlModeText(info))
                    row("Support", supportText(info))
                    row("Battery", batteryText(info.battery))
                    GridRow(alignment: .top) {
                        Text("Memory cards").foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(cardLines(info), id: \.self) { Text($0) }
                        }
                    }
                    row("Over USB", "\(info.operationCount) commands and \(info.propertyCount) settings listed" + (info.vendorExtension.isEmpty ? "" : " · \(info.vendorExtension)"))
                }
                .textSelection(.enabled)
                HStack {
                    Text("Read \(info.readAt.formatted(date: .omitted, time: .standard)). Battery levels from the camera haven't been checked against its own display yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Run Camera Check") { session.runCameraCheck() }
                        .help("Save a full report of what the camera supports to the log folder")
                }
            } else {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Reading the camera…").foregroundStyle(.secondary)
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow(alignment: .top) {
            Text(label).foregroundStyle(.secondary)
            Text(value)
        }
    }

    private func controlModeText(_ info: CameraInfoReport) -> String {
        info.vendorMode ? "Pentax control mode is on" : "Basic mode: shooting and download only"
    }

    private func supportText(_ info: CameraInfoReport) -> String {
        guard let model = info.knownModel else {
            return "Not in PentaxUtility's camera list, so camera control isn't available"
        }
        return model.testedWithPentaxTether
            ? "\(model.name): tested with this app's camera code"
            : "\(model.name): listed, not tested with this app yet"
    }

    private func batteryText(_ battery: BatteryReading?) -> String {
        guard let battery else { return "Not reported by the camera" }
        if let percent = battery.percent {
            return "\(percent)% (the camera reports \(battery.current) on a scale of \(battery.minimum) to \(battery.maximum))"
        }
        return "The camera reports \(battery.current)"
    }

    private func cardLines(_ info: CameraInfoReport) -> [String] {
        guard info.storageReadable else { return ["The camera didn't say"] }
        var lines = info.storages.map { card -> String in
            let name = card.storageDescription.isEmpty ? "Slot \(card.slot)" : card.storageDescription
            let free = ByteCountFormatter.string(fromByteCount: Int64(clamping: card.freeBytes), countStyle: .file)
            let total = ByteCountFormatter.string(fromByteCount: Int64(clamping: card.maxCapacity), countStyle: .file)
            var line = "\(name): \(free) free of \(total)"
            if let images = card.freeImages { line += ", about \(images.formatted()) more photos" }
            if card.isReadOnly { line += ", locked" }
            return line
        }
        if info.emptySlots > 0 { lines.append(info.emptySlots == 1 ? "1 empty slot" : "\(info.emptySlots) empty slots") }
        return lines.isEmpty ? ["No card"] : lines
    }

    // MARK: Current settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Current settings").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                ForEach(session.controls) { control in
                    row(control.title, control.currentLabel)
                }
                if let c = session.conditions {
                    row("Focus", c.afMode == 0 ? "Manual (MF)" : "Autofocus")
                    if let format = c.writingFormat {
                        row("File format", ["JPEG", "RAW", "RAW+JPEG"].indices.contains(Int(format)) ? ["JPEG", "RAW", "RAW+JPEG"][Int(format)] : "Code \(format)")
                    }
                    row("Drive", c.isContinuousDrive ? "Continuous" : "Single frame or timer")
                }
            }
            .textSelection(.enabled)
        }
    }

    // MARK: Photo

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("From a photo").font(.headline)
                Spacer()
                if photo.pinned {
                    Button("Show Newest") { photo.loadNewest(in: settings.folderURL, force: true) }
                }
                Button("Choose Photo…") { choosePhoto() }
            }
            Group {
                if photo.loading {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Reading…").foregroundStyle(.secondary) }
                } else if let details = photo.details {
                    photoDetails(details)
                } else {
                    Text(photo.message ?? "No photo yet.").foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).strokeBorder(dropTargeted ? Color.accentColor : Color.secondary.opacity(0.3),
                                                                        style: StrokeStyle(lineWidth: dropTargeted ? 2 : 1, dash: [5, 4])))
            .dropDestination(for: URL.self) { urls, _ in
                guard let url = urls.first(where: { ImageFormats.isCandidate($0) }) else { return false }
                photo.load(url, pinned: true)
                return true
            } isTargeted: { dropTargeted = $0 }
            Text("Shows the newest photo in the save folder. Drop any Pentax JPEG, PEF or DNG here to read it instead. The shutter count is the number of mechanical shutter releases the camera wrote into the photo. It doesn't count live view or video, and a service can reset it.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func photoDetails(_ d: PhotoDetails) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            row("File", d.url.lastPathComponent)
            row("Camera", [d.metadata?.make, d.metadata?.model].compactMap { $0 }.joined(separator: " ").nonEmpty ?? "Not recorded")
            if let date = d.dateTaken ?? d.metadata?.pentax?.cameraDateTime { row("Taken", date) }
            if let lens = d.lens { row("Lens", lens) }
            if let size = d.pixelSize { row("Size", size) }
            GridRow(alignment: .top) {
                Text("Shutter count").foregroundStyle(.secondary)
                if let count = d.metadata?.pentax?.shutterCount {
                    Text(count.formatted()).font(.title3.weight(.semibold).monospacedDigit())
                } else {
                    Text(d.metadata?.pentax == nil ? "This photo has no Pentax maker notes." : "Not recorded in this photo.")
                }
            }
            if let temperature = d.metadata?.pentax?.cameraTemperature {
                row("Camera temperature", "\(temperature) °C")
            }
        }
        .textSelection(.enabled)
    }

    private func choosePhoto() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = settings.folderURL
        panel.message = "Choose a photo to read its shutter count and camera details."
        if panel.runModal() == .OK, let url = panel.url {
            photo.load(url, pinned: true)
        }
    }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}
