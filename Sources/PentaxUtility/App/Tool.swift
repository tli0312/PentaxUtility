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
        case .tether: return nil
        case .liveView, .cameraInfo: return "0.1"
        case .hotPixels, .starFocus: return "0.2"
        case .filmScan, .afFineTune: return "0.3"
        case .lensTest, .focusStack: return "0.4"
        case .pixelShift: return "0.5"
        }
    }

    /// What the tool will do, in a sentence.
    var summary: String {
        switch self {
        case .tether:
            return "Take photos from the Mac, change exposure settings, and save every shot to a folder."
        case .liveView:
            return "The camera's live view on the Mac, with focus steps, autofocus and a full-size focus check shot."
        case .cameraInfo:
            return "Model, firmware, battery, shutter count and other details read from the camera and its photos."
        case .hotPixels:
            return "Takes a dark frame and lists the pixels that are stuck bright, so you can compare over time."
        case .starFocus:
            return "Measures star size frame by frame while you focus, so you can find sharp focus at night."
        case .filmScan:
            return "Shoots film negatives on a light table and turns them into positives."
        case .afFineTune:
            return "Shoots a focus chart at each fine-tune value and shows which one is sharpest."
        case .lensTest:
            return "Shoots a test chart and measures sharpness across the frame, centre and corners."
        case .focusStack:
            return "Shoots a series of photos with the focus moving a step each time, ready to merge in another app."
        case .pixelShift:
            return "Helps shoot Pixel Shift photos and hands them to an app that merges them."
        }
    }

    /// A note shown on the placeholder until the tool is built.
    var note: String? {
        switch self {
        case .liveView:
            return "For now, live view and the focus buttons are in Tether, under Experimental."
        case .cameraInfo:
            return "For now, Camera > Run Camera Check saves a report on what the camera supports."
        case .focusStack, .pixelShift:
            return "Merging the photos is left to apps made for it, such as Helicon Focus, Zerene Stacker or RawTherapee."
        default:
            return nil
        }
    }
}
