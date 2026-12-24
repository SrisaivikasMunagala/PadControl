import Foundation

enum OverlayMode: String, Codable, CaseIterable, Sendable {
    case minimal
    case fullPad
    case off
}

enum OverlayPosition: String, Codable, CaseIterable, Sendable {
    case bottomCentre
    case besidePointer
}

struct AppSettings: Codable, Equatable, Sendable {
    var activationKey: ActivationKey = ActivationKey()
    var launchAtLogin: Bool = false
    var overlayMode: OverlayMode = .minimal
    var overlayPosition: OverlayPosition = .bottomCentre
    var hapticsEnabled: Bool = true
    var hasCompletedOnboarding: Bool = false
}

struct ActivationKey: Codable, Equatable, Sendable {
    var modifiers: [ModifierSpec] = [ModifierSpec(modifier: .command, side: .right)]
}

struct ModifierSpec: Codable, Equatable, Sendable {
    enum Modifier: String, Codable, CaseIterable, Sendable {
        case command, option, control, shift, fn
    }

    enum Side: String, Codable, CaseIterable, Sendable {
        case left, right, either
    }

    var modifier: Modifier
    var side: Side
}

struct Layout: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var name: String
    var appBundleID: String?
    var leftSlider: SliderConfig?
    var rightSlider: SliderConfig?
    var bottomSlider: SliderConfig?
    var buttons: [ButtonConfig]
    var bottomButtons: [ButtonConfig] = []
    var gestures: [GestureBinding]
    var isTemplateCopy: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, name, appBundleID, leftSlider, rightSlider, bottomSlider, buttons, bottomButtons, gestures, isTemplateCopy
    }

    init(
        id: UUID = UUID(),
        name: String,
        appBundleID: String? = nil,
        leftSlider: SliderConfig? = nil,
        rightSlider: SliderConfig? = nil,
        bottomSlider: SliderConfig? = nil,
        buttons: [ButtonConfig] = [],
        bottomButtons: [ButtonConfig] = [],
        gestures: [GestureBinding] = [],
        isTemplateCopy: Bool = false
    ) {
        self.id = id
        self.name = name
        self.appBundleID = appBundleID
        self.leftSlider = leftSlider
        self.rightSlider = rightSlider
        self.bottomSlider = bottomSlider
        self.buttons = buttons
        self.bottomButtons = bottomButtons
        self.gestures = gestures
        self.isTemplateCopy = isTemplateCopy
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        appBundleID = try container.decodeIfPresent(String.self, forKey: .appBundleID)
        leftSlider = try container.decodeIfPresent(SliderConfig.self, forKey: .leftSlider)
        rightSlider = try container.decodeIfPresent(SliderConfig.self, forKey: .rightSlider)
        bottomSlider = try container.decodeIfPresent(SliderConfig.self, forKey: .bottomSlider)
        buttons = try container.decodeIfPresent([ButtonConfig].self, forKey: .buttons) ?? []
        bottomButtons = try container.decodeIfPresent([ButtonConfig].self, forKey: .bottomButtons) ?? []
        gestures = try container.decodeIfPresent([GestureBinding].self, forKey: .gestures) ?? []
        isTemplateCopy = try container.decodeIfPresent(Bool.self, forKey: .isTemplateCopy) ?? false
    }
}

struct SliderConfig: Codable, Equatable, Sendable {
    var action: SliderAction
    var customShortcutPositive: KeyShortcut? = nil
    var customShortcutNegative: KeyShortcut? = nil
}

struct ButtonConfig: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var action: PadAction
    var label: String
    var systemImage: String
    var widthFraction: Double? = nil
}

struct GestureBinding: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var name: String
    var samples: [[StrokePoint]]
    var action: PadAction
}

struct StrokePoint: Codable, Equatable, Sendable {
    var x: Double
    var y: Double
    var t: Double
}

enum PadAction: Codable, Equatable, Sendable {
    // media / system
    case playPause, nextTrack, previousTrack, muteToggle
    case sleepDisplay, lockScreen, screenshotInteractive, screenshotFull
    case missionControl, appWindows, showDesktop, spotlight
    // editing / navigation
    case copy, paste, cut, undo, redo, selectAll
    case newTab, closeTab, nextTab, browserBack, browserForward, reload
    case minimizeWindow, toggleFullScreen, switchToLastApp
    // openers
    case openApp(bundleID: String)
    case openFile(path: String)
    case openFolder(path: String)
    case openURL(String)
    // general
    case keyboardShortcut(KeyShortcut)
    case typeText(String)
    case runShortcut(name: String)
    case none
}

struct KeyShortcut: Codable, Equatable, Sendable {
    var keyCode: UInt16
    var modifiers: UInt32
    var displayString: String
}

enum SliderAction: String, Codable, CaseIterable, Sendable {
    case volume, brightness, keyboardBrightness
    case scroll, zoom
    case switchApps, switchTabs, switchDesktops
    case undoRedo, mediaScrub
    case customPair
}
