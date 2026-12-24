import SwiftUI

struct PermissionsView: View {
    var permissionManager: PermissionManager

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: permissionManager.isAccessibilityGranted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                .font(.system(size: 40))
                .foregroundStyle(permissionManager.isAccessibilityGranted ? .green : .orange)

            Text(permissionManager.isAccessibilityGranted ? "Accessibility Permission Granted" : "Welcome to PadControl")
                .font(.headline)

            Text("PadControl turns your trackpad into a temporary control pad only while you hold your activation key. It needs Accessibility access to freeze the pointer and send shortcuts or media actions. Touches are never recorded or sent off your Mac.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 460)

            HStack(spacing: 12) {
                Button("Grant Accessibility…") {
                    permissionManager.requestPermissionAndOpenSettings()
                }
                .buttonStyle(.borderedProminent)

                Button("Open System Settings") {
                    permissionManager.openAccessibilitySettings()
                }

                Button("Refresh Status") {
                    permissionManager.refresh()
                }
            }

            if !permissionManager.isAccessibilityGranted {
                Text("If you just toggled Accessibility ON in System Settings, click Refresh Status or restart PadControl.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
