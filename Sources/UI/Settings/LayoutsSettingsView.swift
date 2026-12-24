import SwiftUI

struct LayoutsSettingsView: View {
    var store: Store

    var body: some View {
        List(store.layouts) { layout in
            HStack {
                Text(layout.name)
                Spacer()
                Text(layout.appBundleID ?? "Global")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
