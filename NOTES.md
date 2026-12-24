# PadControl — Engineering & Private-API Notes

## Phase 0
- Toolchain: Xcode 26.2 (Build 17C52), XcodeGen 2.49.1.
- Code signing: No local Developer ID / Apple Development certificate found in keychain (`security find-identity -v -p codesigning` returned 0 identities). Using ad-hoc signing (`CODE_SIGN_IDENTITY = "-"`) for Phase 0. Before Phase 2 (Accessibility TCC grant), create a consistent local self-signed code-signing certificate so Accessibility permission persists across rebuilds.
