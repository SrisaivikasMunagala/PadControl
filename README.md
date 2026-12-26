# PadControl

A native macOS menu-bar app that turns your built-in or Magic Trackpad into a temporary control pad—edge sliders, top/bottom buttons, and custom drawn gestures—**only while you hold a modifier key** (default: **Right ⌘**). Release the key and your trackpad returns to 100% normal.

---

## Download & Install (No Xcode Required)

1. Download **`PadControl.dmg`** from the [Latest GitHub Release](https://github.com/SrisaivikasMunagala/PadControl/releases/latest).
2. Open `PadControl.dmg` and drag **PadControl** into **Applications**.
3. Open **PadControl** from **Spotlight** (`⌘Space` → *PadControl*) or **Applications**.
   - **First-launch Gatekeeper note:** If macOS says *"Apple cannot check it for malicious software"*, dismiss the dialog, open **System Settings → Privacy & Security**, and click **Open Anyway**.
4. When the **Welcome to PadControl** window opens, click **Grant Accessibility…** and toggle **PadControl** ON in **System Settings → Privacy & Security → Accessibility**.

---

## Quick Walkthrough

### 1. Hold to Activate
- **Hold Right ⌘** (customizable in **Settings → General**) → Pad mode turns ON, your cursor freezes, and the overlay pill appears.
- **Release Right ⌘** → Pad mode turns OFF instantly and your cursor unfreezes.
- **2+ fingers always belong to macOS** — two-finger scrolling, pinch-to-zoom, and desktop swipes continue working normally even while holding Right ⌘.

### 2. Trackpad Zones (1 Finger)
| Zone | Default Behaviour |
|---|---|
| **Left Edge** | Vertical slider → **Display Brightness** |
| **Right Edge** | Vertical slider → **System Volume** |
| **Bottom Edge** | 3 media buttons → **Previous**, **Play/Pause**, **Next** *(or switch to a horizontal slider like Switch Tabs in Settings → Pad)* |
| **Top Edge** | Empty by default — add up to 8 custom buttons in **Settings → Buttons** |
| **Centre** | **Quick tap** clicks under the frozen cursor on release; **Draw** triggers a trained gesture |

### 3. Training Custom Gestures
1. Open **Settings → Gestures** and click **Add Gesture…**.
2. Click **Start**, then draw your shape **3 times** on your trackpad (it stops automatically at `3 / 3`).
3. Give it a name, choose any action (e.g., *Mission Control*, *Open App*, *Keyboard Shortcut*, *Run Apple Shortcut*), and click **Save**.
4. Hold **Right ⌘** and draw that shape in the centre of your trackpad to trigger it.

### 4. Per-App Layouts & Templates
- Open **Settings → Layouts** and click **Add App…** to create a dedicated layout for any app (e.g., Safari, Chrome, Xcode, Spotify).
- Use **Apply Template…** to load built-in presets for 40+ apps and workflows.
- PadControl switches layouts automatically whenever you switch apps.

### 5. Tip: Full-Pad Overlay
In **Settings → General → Overlay Mode**, switch from **Minimal** to **Full Pad** to see a live map of all active zones, button icons, and your finger position while learning your layout.

---

## Build from Source

```bash
brew install xcodegen            # once
cd PadControl
xcodegen generate                # creates PadControl.xcodeproj from project.yml
xcodebuild -project PadControl.xcodeproj -scheme PadControl -configuration Debug build
xcodebuild -project PadControl.xcodeproj -scheme PadControl -configuration Debug test
```
