import Foundation
import ImageKit
import PTPKit

/// The key for body IDs: 32 random bytes made the first time they are
/// needed and kept in Application Support/PentaxUtility/BodySalt, readable
/// only by you. The serial number itself is never saved; only the ID made
/// from it with this key is. Deleting the file gives every camera a new ID,
/// so their histories start again under the new one.
enum BodySalt {
    static let value: Data = load()

    /// Application Support/PentaxUtility, where the key and the camera list are kept.
    static let folder: URL = {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support.appendingPathComponent("PentaxUtility", isDirectory: true)
    }()

    static var file: URL { folder.appendingPathComponent("BodySalt") }

    private static func load() -> Data {
        if let data = try? Data(contentsOf: file), data.count >= 16 { return data }
        let salt = BodyIdentity.makeSalt()
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        // Made readable by you alone before the key goes in.
        if fm.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]) {
            try? salt.write(to: file)
        }
        return salt
    }

    /// The body ID for a serial read from a photo.
    static func bodyID(_ serial: CameraSerial?) -> String? {
        serial.flatMap { BodyIdentity.bodyID(serial: $0.value, salt: value) }
    }

    /// The body ID for a serial the camera gave over USB.
    static func bodyID(_ serial: USBSerialNumber?) -> String? {
        serial.flatMap { BodyIdentity.bodyID(serial: $0.value, salt: value) }
    }
}

/// The camera bodies seen on this Mac, their names, and which older history
/// goes with which. Saved in Application Support/PentaxUtility/Bodies.json.
@MainActor
final class BodyRegistry: ObservableObject {
    @Published private(set) var directory = BodyDirectory()
    @Published private(set) var message: String?

    private static var file: URL { BodySalt.folder.appendingPathComponent("Bodies.json") }

    init() {
        load()
    }

    /// Notes a body seen now, from the camera or a photo.
    func note(_ id: String?, model: String) {
        guard let id, !id.isEmpty else { return }
        var updated = directory
        if updated.note(id: id, model: model, at: Date()) {
            directory = updated
            save()
        }
    }

    /// Makes `other` a second ID of `id`'s body.
    func link(_ other: String, to id: String) {
        var updated = directory
        updated.link(other, to: id)
        if updated != directory {
            directory = updated
            save()
        }
    }

    func setNickname(_ name: String, for id: String) {
        var updated = directory
        updated.setNickname(name, for: id)
        if updated != directory {
            directory = updated
            save()
        }
    }

    /// Gives a model's history from before 0.9.6 to one of its bodies.
    func setOlderHistoryOwner(_ id: String, model: String) {
        var updated = directory
        updated.olderHistoryOwner[HealthLog.bodyKey(model)] = updated.canonical(id)
        if updated != directory {
            directory = updated
            save()
        }
    }

    func groupKey(model: String, bodyID: String?) -> String {
        directory.groupKey(model: model, bodyID: bodyID)
    }

    func name(model: String, bodyID: String?) -> String {
        directory.name(model: model, bodyID: bodyID)
    }

    // MARK: Saving

    private func save() {
        do {
            try FileManager.default.createDirectory(at: BodySalt.folder, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
            try encoder.encode(directory).write(to: Self.file, options: .atomic)
        } catch {
            message = "Couldn't save the camera list: \(error.localizedDescription)"
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: Self.file) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let saved = try? decoder.decode(BodyDirectory.self, from: data) {
            directory = saved
        }
    }
}
