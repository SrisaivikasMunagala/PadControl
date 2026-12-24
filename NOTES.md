# PadControl — Engineering & Private-API Notes

## Phase 0
- Toolchain: Xcode 26.2 (Build 17C52), XcodeGen 2.49.1.
- Code signing: No local Developer ID / Apple Development certificate found in keychain (`security find-identity -v -p codesigning` returned 0 identities). Using ad-hoc signing (`CODE_SIGN_IDENTITY = "-"`) for Phase 0. Before Phase 2 (Accessibility TCC grant), create a consistent local self-signed code-signing certificate so Accessibility permission persists across rebuilds.

## Phase 1 — Multitouch Spike (macOS 26.2, arm64, Built-in Trackpad 0x6e 26x18)
- `dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY)` succeeded.
- `sizeof(MTTouch) == 96`. All struct fields (`identifier`, `state`, `normalizedVector.position`, `size`, `majorAxis`, `minorAxis`, `density`) aligned cleanly.
- **Coordinate orientation:** `x` ∈ `[0.0, 1.0]` left → right; `y` ∈ `[0.0, 1.0]` bottom → top (bottom-left observed `(0.055, 0.045)`, top-right `(0.958, 0.906)`). No Y-flip required.
- **State lifecycle (`MTState`):**
  - `1` (`MTStateStarting`) → `3` (`MTStateMakeContact`) → `4` (`MTStateTouching`, held during contact/movement) → `5` (`MTStateBreakContact`) → `6` (`MTStateLingerInRange`) → `7` (`MTStateOutOfRange`, `size=0.000`, final frame before identifier disappears).
- **Finger vs. Palm `size` range (CRITICAL):**
  - Normal finger: `size` ramps `0.11–0.42` on `st=1`, settles at **`0.35–0.97`** (`majorAxis` `7.4–10.0`, `minorAxis` `6.5–9.1`). Two-finger / edge-of-palm secondary touches up to `size ~1.6` (`majorAxis ~22`).
  - Palm resting: `size` starts at `3.4–8.3` on `st=1` and reaches **`8.9–13.28`** (`majorAxis` `44–68`, `minorAxis` `18–33`).
  - **Calibration decision:** `size` is NOT normalized to `0..1`. Use `palmSizeThreshold = 2.5` (instead of `0.35`) so normal fingers pass and palms are rejected cleanly.
- **Magic Trackpad:** Not connected during Phase 1 capture; `MTDeviceCreateList()` + `MTDeviceIsBuiltIn()` + `MTDeviceGetDeviceID()` are wired to support multiple simultaneous devices.

## Phase 2 — Input Pipeline Notes
- `ActivationMonitor` must use `.defaultTap` (not `.listenOnly`), because `.listenOnly` requires Input Monitoring permission whereas `.defaultTap` works under Accessibility alone.
- `EventSuppressor` must use `.cghidEventTap` (not `.cgSessionEventTap`), because `CGAssociateMouseAndMouseCursorPosition(0)` only freezes cursor movement when `PadControl` is frontmost; `.cghidEventTap` drops `mouseMoved` / click events at the HID level before WindowServer moves the cursor in any app.

## Phase 8 — Sliders, the rest
- **Keyboard Brightness (§11.7):** Implemented `KeyboardBrightnessController` probing `CoreBrightness.framework` (`KeyboardBrightnessClient`) with `isAvailable` check and disabling the option in `PadSettingsView` when unavailable.
- **Media Scrub (§11.8):** Using the arrow-key fallback (5 `←`/`→` presses per detent in the front media app) rather than private `MediaRemote.framework` due to macOS entitlement restrictions.
