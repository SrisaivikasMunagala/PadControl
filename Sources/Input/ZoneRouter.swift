import Foundation

enum SliderSide: Equatable, Hashable, Sendable {
    case left
    case right
    case bottom
}

enum PadZone: Equatable, Hashable, Sendable {
    case buttons
    case bottomButtons
    case slider(SliderSide)
    case centre
    case ignored
}

struct ZoneConfiguration: Equatable, Sendable {
    var buttonsEnabled: Bool = true
    var bottomButtonsEnabled: Bool = false
    var leftSliderEnabled: Bool = true
    var rightSliderEnabled: Bool = true
    var bottomSliderEnabled: Bool = false
    var centreEnabled: Bool = true

    init(
        buttonsEnabled: Bool = true,
        bottomButtonsEnabled: Bool = false,
        leftSliderEnabled: Bool = true,
        rightSliderEnabled: Bool = true,
        bottomSliderEnabled: Bool = false,
        centreEnabled: Bool = true
    ) {
        self.buttonsEnabled = buttonsEnabled
        self.bottomButtonsEnabled = bottomButtonsEnabled
        self.leftSliderEnabled = leftSliderEnabled
        self.rightSliderEnabled = rightSliderEnabled
        self.bottomSliderEnabled = bottomSliderEnabled
        self.centreEnabled = centreEnabled
    }

    init(layout: Layout, centreEnabled: Bool = true) {
        self.buttonsEnabled = !layout.buttons.isEmpty
        self.bottomButtonsEnabled = !layout.bottomButtons.isEmpty
        self.leftSliderEnabled = layout.leftSlider != nil
        self.rightSliderEnabled = layout.rightSlider != nil
        self.bottomSliderEnabled = layout.bottomSlider != nil && layout.bottomButtons.isEmpty
        self.centreEnabled = centreEnabled
    }
}

struct ZoneRouter: Sendable {
    static let topButtonBandHeight: Double = 0.14
    static let leftSliderWidth: Double = 0.13
    static let rightSliderWidth: Double = 0.13
    static let bottomSliderHeight: Double = 0.13

    static func route(x: Double, y: Double, config: ZoneConfiguration) -> PadZone {
        let anyEnabled = config.buttonsEnabled
            || config.bottomButtonsEnabled
            || config.leftSliderEnabled
            || config.rightSliderEnabled
            || config.bottomSliderEnabled
            || config.centreEnabled
        guard anyEnabled else {
            return .ignored
        }

        if y >= (1.0 - topButtonBandHeight) {
            if config.buttonsEnabled {
                return .buttons
            }
            if config.leftSliderEnabled && x <= leftSliderWidth {
                return .slider(.left)
            }
            if config.rightSliderEnabled && x >= (1.0 - rightSliderWidth) {
                return .slider(.right)
            }
            return config.centreEnabled ? .centre : .ignored
        }

        if x <= leftSliderWidth {
            if config.leftSliderEnabled {
                return .slider(.left)
            }
            return config.centreEnabled ? .centre : .ignored
        }

        if x >= (1.0 - rightSliderWidth) {
            if config.rightSliderEnabled {
                return .slider(.right)
            }
            return config.centreEnabled ? .centre : .ignored
        }

        if y <= bottomSliderHeight {
            if config.bottomButtonsEnabled {
                return .bottomButtons
            }
            if config.bottomSliderEnabled {
                return .slider(.bottom)
            }
            return config.centreEnabled ? .centre : .ignored
        }

        return config.centreEnabled ? .centre : .ignored
    }
}
