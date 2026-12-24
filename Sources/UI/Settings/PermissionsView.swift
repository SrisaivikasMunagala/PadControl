import SwiftUI

struct PermissionsView: View {
    var permissionManager: PermissionManager

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: permissionManager.isAccessibilityGranted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                .font(.system(size: 40))
                .foregroundStyle(permissionManager.isAccessibilityGranted ? .green : .orange)

            Text(permissionManager.isAccessibilityGranted ? "Accessibility Permission Granted" : "Accessibility Permission Required")
                .font(.headline)

            Text("PadControl needs Accessibility access to freeze the pointer and send keyboard or media actions while you hold the activation key. Touches are never recorded or sent off your Mac.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 460)

            HStack(spacing: 12) {
                Button("Open System Settings") {
                    permissionManager.openAccessibilitySettings()
                }
                .buttonStyle(.borderedProminent)

                Button("Refresh Status") {
                    permissionManager.refresh()
                }
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
