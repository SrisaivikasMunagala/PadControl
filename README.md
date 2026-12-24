# PadControl

A native macOS menu-bar app that turns a built-in or Magic Trackpad into a temporary control pad while holding a modifier key.

## Build & Run

```bash
brew install xcodegen            # once
cd PadControl
xcodegen generate                # creates PadControl.xcodeproj from project.yml
xcodebuild -project PadControl.xcodeproj -scheme PadControl -configuration Debug build
```

Run tests:

```bash
xcodebuild -project PadControl.xcodeproj -scheme PadControl -configuration Debug test
```

First run: grant Accessibility in **System Settings > Privacy & Security > Accessibility**.
