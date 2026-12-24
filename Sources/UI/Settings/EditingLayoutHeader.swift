import SwiftUI

struct EditingLayoutHeader: View {
    @Bindable var store: Store

    var body: some View {
        HStack(spacing: 8) {
            Text("Editing Layout:")
                .font(.caption)
                .foregroundStyle(.secondary)

            Picker("Editing Layout", selection: $store.selectedLayoutID) {
                ForEach(store.layouts) { layout in
                    Text(layout.appBundleID == nil ? "\(layout.name) (Global)" : layout.name)
                        .tag(Optional(layout.id))
                }
            }
            .labelsHidden()
            .frame(maxWidth: 220)

            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
