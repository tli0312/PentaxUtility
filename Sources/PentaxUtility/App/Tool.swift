import Foundation

/// The tools in the sidebar. Each one gets its own folder under Tools/ when
/// it is built; until then the sidebar shows which version it is planned for.
enum Tool: String, CaseIterable, Identifiable {
    case tether
    case liveView
    case cameraInfo
    case hotPixels
    case starFocus
    case filmScan
    case afFineTune
    case lensTest
    case focusStack
    case pixelShift

    enum Group: String, CaseIterable {
        case shooting = "Shooting"
        case camera = "Camera"
        case focusAndLens = "Focus and lens"
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tether: return "Tether"
        case .liveView: return "Live View"
        case .cameraInfo: return "Camera Info"
        case .hotPixels: return "Hot Pixel Check"
        case .starFocus: return "Star Focus Meter"
        case .filmScan: return "Film Scanning"
        case .afFineTune: return "AF Fine-Tune Helper"
        case .lensTest: return "Lens Test"
        case .focusStack: return "Focus Stacking"
        case .pixelShift: return "Pixel Shift"
        }
    }

    var systemImage: String {
        switch self {
        case .tether: return "cable.connector"
        case .liveView: return "video"
        case .cameraInfo: return "info.circle"
        case .hotPixels: return "circle.dotted"
        case .starFocus: return "star"
        case .filmScan: return "film"
        case .afFineTune: return "scope"
        case .lensTest: return "camera.aperture"
        case .focusStack: return "square.stack.3d.up"
        case .pixelShift: return "square.grid.3x3"
        }
    }

    var group: Group {
        switch self {
        case .tether, .liveView, .focusStack, .pixelShift, .filmScan: return .shooting
        case .cameraInfo, .hotPixels: return .camera
        case .starFocus, .afFineTune, .lensTest: return .focusAndLens
        }
    }

    /// The version the tool is planned for, or nil when it works now.
    var plannedVersion: String? {
        switch self {
        case .tether, .liveView, .cameraInfo, .hotPixels, .afFineTune, .filmScan, .lensTest, .focusStack, .pixelShift: return nil
        case .starFocus: return "0.6"
        }
    }

    /// What the tool will do, in a sentence.
    var summary: String {
        switch self {
        case .tether:
            return "Take photos from the Mac, change exposure settings, and save every shot to a folder."
        case .liveView:
            return "The camera's live view with a grid, histogram and focus peaking, focus steps, and a full-size focus check shot."
        case .cameraInfo:
            return "Model, firmware, battery and memory cards from the camera, and the shutter count from a photo."
        case .hotPixels:
            return "Takes a dark frame with the cap on, finds the pixels that stay bright, and compares them with earlier checks."
        case .starFocus:
            return "Measures star size frame by frame while you focus, so you can find sharp focus at night."
        case .filmScan:
            return "Shows a negative as a positive in live view, and turns each shot or a whole folder of scans into 16-bit positive TIFFs."
        case .afFineTune:
            return "Shoots a target at each AF Fine Adjustment value you set on the camera and shows which one is sharpest."
        case .lensTest:
            return "Shoots a printed chart at each aperture and measures sharpness (MTF50) and light falloff in the centre, halfway out and in the corners."
        case .focusStack:
            return "Shoots a series with the focus moving a set number of steps each time, into its own folder, ready to merge in another app."
        case .pixelShift:
            return "Merges the four frames of a Pixel Shift RAW file into one full-colour 16-bit TIFF, with motion correction, as each shot arrives or from files."
        }
    }

    /// A note shown on the placeholder until the tool is built.
    var note: String? {
        switch self {
        case .focusStack:
            return "Merging the photos is left to apps made for it, such as Helicon Focus, Zerene Stacker or RawTherapee."
        default:
            return nil
        }
    }
}
