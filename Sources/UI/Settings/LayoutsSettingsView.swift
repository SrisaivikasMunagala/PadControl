import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct LayoutsSettingsView: View {
    @Bindable var store: Store
    var onEditLayout: () -> Void = {}
    @State private var errorMessage: String?
    @State private var templates: [Layout] = Templates.loadAll()

    private var selectedLayout: Layout? {
        store.layouts.first { $0.id == store.selectedLayoutID } ?? store.layouts.first
    }

    private var primaryGlobalLayoutID: UUID? {
        store.layouts.first(where: { $0.appBundleID == nil })?.id
    }

    private var canDeleteSelected: Bool {
        guard let selectedLayout else { return false }
        return selectedLayout.id != primaryGlobalLayoutID
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Menu("Add App…") {
                    Section("Running Apps") {
                        ForEach(runningApps(), id: \.bundleID) { app in
                            Button(app.name) {
                                addAppLayout(name: app.name, bundleID: app.bundleID)
                            }
                        }
                    }
                    Divider()
                    Button("Choose Application…") {
                        pickAppFromDisk()
                    }
                }

                Button("Duplicate") {
                    duplicateSelected()
                }
                .disabled(selectedLayout == nil)

                Menu("Apply Template…") {
                    let everyday = templates.filter { $0.appBundleID == nil }
                    let apps = templates.filter { $0.appBundleID != nil }
                    Section("Everyday") {
                        ForEach(everyday) { tpl in
                            Button(tpl.name) {
                                applyTemplate(tpl)
                            }
                        }
                    }
                    Section("Apps") {
                        ForEach(apps) { tpl in
                            Button(tpl.name) {
                                applyTemplate(tpl)
                            }
                        }
                    }
                }
                .disabled(selectedLayout == nil)

                Button("Export…") {
                    exportSelected()
                }
                .disabled(selectedLayout == nil)

                Button("Import…") {
                    importLayoutFile()
                }

                Spacer()

                Button("Delete", role: .destructive) {
                    deleteSelected()
                }
                .disabled(!canDeleteSelected)
            }
            .padding()

            Divider()

            List(store.layouts, selection: $store.selectedLayoutID) { layout in
                layoutRow(layout)
                    .tag(layout.id)
            }
        }
        .alert("Layout Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder
    private func layoutRow(_ layout: Layout) -> some View {
        let missing = store.missingTargets(in: layout)
        HStack(spacing: 12) {
            if let bundleID = layout.appBundleID,
               let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
            } else {
                Image(systemName: layout.appBundleID == nil ? "globe" : "app.dashed")
                    .font(.system(size: 18))
                    .frame(width: 24, height: 24)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(layout.name)
                    .font(.headline)
                Text(layout.appBundleID ?? "Global (default)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if !missing.isEmpty {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(missing.joined(separator: "\n"))
            }

            Text("\(layout.buttons.count + layout.bottomButtons.count) btn • \(layout.gestures.count) gest")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("Edit") {
                store.selectedLayoutID = layout.id
                onEditLayout()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.vertical, 4)
    }

    private func runningApps() -> [(name: String, bundleID: String)] {
        let selfID = Bundle.main.bundleIdentifier
        var seen = Set<String>()
        var result: [(name: String, bundleID: String)] = []
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  let id = app.bundleIdentifier,
                  id != selfID,
                  !seen.contains(id) else {
                continue
            }
            seen.insert(id)
            result.append((name: app.localizedName ?? id, bundleID: id))
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func pickAppFromDisk() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url,
           let bundle = Bundle(url: url), let id = bundle.bundleIdentifier {
            let name = url.deletingPathExtension().lastPathComponent
            addAppLayout(name: name, bundleID: id)
        }
    }

    private func addAppLayout(name: String, bundleID: String) {
        if let existing = store.layouts.first(where: { $0.appBundleID == bundleID }) {
            store.selectedLayoutID = existing.id
            return
        }
        let base = store.layouts.first(where: { $0.appBundleID == nil }) ?? Store.defaultGlobalLayout()
        let newLayout = Layout(
            name: name,
            appBundleID: bundleID,
            leftSlider: base.leftSlider,
            rightSlider: base.rightSlider,
            bottomSlider: base.bottomSlider,
            buttons: base.buttons,
            bottomButtons: base.bottomButtons,
            gestures: []
        )
        store.layouts.append(newLayout)
        store.selectedLayoutID = newLayout.id
        store.saveLayouts()
    }

    private func applyTemplate(_ template: Layout) {
        guard let selectedLayout,
              let idx = store.layouts.firstIndex(where: { $0.id == selectedLayout.id }) else {
            return
        }
        store.layouts[idx].leftSlider = template.leftSlider
        store.layouts[idx].rightSlider = template.rightSlider
        store.layouts[idx].bottomSlider = template.bottomSlider
        store.layouts[idx].buttons = template.buttons.map {
            ButtonConfig(action: $0.action, label: $0.label, systemImage: $0.systemImage, widthFraction: $0.widthFraction)
        }
        store.layouts[idx].bottomButtons = template.bottomButtons.map {
            ButtonConfig(action: $0.action, label: $0.label, systemImage: $0.systemImage, widthFraction: $0.widthFraction)
        }
        store.layouts[idx].gestures = template.gestures
        store.layouts[idx].isTemplateCopy = true
        store.saveLayouts()
    }

    private func duplicateSelected() {
        guard let selectedLayout else { return }
        var copy = selectedLayout
        copy.id = UUID()
        copy.name = "\(selectedLayout.name) Copy"
        copy.appBundleID = nil
        store.layouts.append(copy)
        store.selectedLayoutID = copy.id
        store.saveLayouts()
    }

    private func deleteSelected() {
        guard let selectedLayout, canDeleteSelected else { return }
        store.layouts.removeAll { $0.id == selectedLayout.id }
        store.selectedLayoutID = primaryGlobalLayoutID ?? store.layouts.first?.id
        store.saveLayouts()
    }

    private func exportSelected() {
        guard let selectedLayout else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "padlayout") ?? .json]
        panel.nameFieldStringValue = "\(selectedLayout.name).padlayout"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try store.exportLayoutData(selectedLayout)
                try data.write(to: url, options: .atomic)
            } catch {
                errorMessage = "Export failed: \(error.localizedDescription)"
            }
        }
    }

    private func importLayoutFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "padlayout") ?? .json, .json]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try Data(contentsOf: url)
                let imported = try store.importLayout(from: data)
                store.selectedLayoutID = imported.id
            } catch {
                errorMessage = "Import failed: \(error.localizedDescription)"
            }
        }
    }
}
