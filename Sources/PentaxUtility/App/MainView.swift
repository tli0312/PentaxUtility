import SwiftUI

/// The main window: a sidebar of tools and the chosen tool beside it. The
/// camera connects as soon as the window opens, whichever tool is shown.
struct MainView: View {
    @ObservedObject var session: CameraSession
    @ObservedObject var settings: AppSettings
    /// The tool last shown, kept between launches.
    @SceneStorage("selectedTool") private var savedTool = Tool.tether.rawValue
    /// The sidebar selection. A plain @State, not a binding built over
    /// @SceneStorage: with the built binding the row highlighted but the
    /// detail pane didn't change.
    @State private var selection: Tool? = .tether

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(Tool.Group.allCases, id: \.self) { group in
                    Section(group.rawValue) {
                        ForEach(Tool.allCases.filter { $0.group == group }) { tool in
                            ToolRow(tool: tool).tag(tool as Tool?)
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
        } detail: {
            let tool = selection ?? .tether
            // .id makes SwiftUI build the new tool's view instead of trying to
            // update the old one in place, which NavigationSplitView can skip.
            detail(for: tool)
                .id(tool)
        }
        .onAppear {
            selection = Tool(rawValue: savedTool) ?? .tether
            session.start()
        }
        .onChange(of: selection) { _, tool in
            savedTool = (tool ?? .tether).rawValue
        }
    }

    @ViewBuilder private func detail(for tool: Tool) -> some View {
        switch tool {
        case .tether:
            TetherView(session: session, settings: settings)
        case .liveView:
            LiveViewTool(session: session, settings: settings, liveView: session.liveView)
        case .cameraInfo:
            CameraInfoTool(session: session, settings: settings)
        default:
            PlannedToolView(tool: tool)
        }
    }
}

private struct ToolRow: View {
    let tool: Tool

    var body: some View {
        HStack {
            Label(tool.title, systemImage: tool.systemImage)
            Spacer()
            if let version = tool.plannedVersion {
                Text(version)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .help("Planned for version \(version)")
            }
        }
        .foregroundStyle(tool.plannedVersion == nil ? Color.primary : Color.secondary)
    }
}

/// Shown for a tool that isn't built yet.
struct PlannedToolView: View {
    let tool: Tool

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: tool.systemImage)
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(tool.title)
                .font(.title2.weight(.semibold))
            Text(tool.summary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            if let version = tool.plannedVersion {
                Text("Planned for version \(version).")
                    .foregroundStyle(.secondary)
            }
            if let note = tool.note {
                Text(note)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
