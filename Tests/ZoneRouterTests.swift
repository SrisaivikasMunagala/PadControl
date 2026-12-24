import XCTest
@testable import PadControl

final class ZoneRouterTests: XCTestCase {
    private let allEnabled = ZoneConfiguration(
        buttonsEnabled: true,
        leftSliderEnabled: true,
        rightSliderEnabled: true,
        bottomSliderEnabled: true,
        centreEnabled: true
    )

    func testTopBandAndCornersBelongToButtons() {
        XCTAssertEqual(ZoneRouter.route(x: 0.5, y: 0.90, config: allEnabled), .buttons)
        XCTAssertEqual(ZoneRouter.route(x: 0.05, y: 0.92, config: allEnabled), .buttons)
        XCTAssertEqual(ZoneRouter.route(x: 0.95, y: 0.86, config: allEnabled), .buttons)
    }

    func testSlidersInBands() {
        XCTAssertEqual(ZoneRouter.route(x: 0.05, y: 0.50, config: allEnabled), .slider(.left))
        XCTAssertEqual(ZoneRouter.route(x: 0.13, y: 0.50, config: allEnabled), .slider(.left))
        XCTAssertEqual(ZoneRouter.route(x: 0.92, y: 0.50, config: allEnabled), .slider(.right))
        XCTAssertEqual(ZoneRouter.route(x: 0.87, y: 0.50, config: allEnabled), .slider(.right))
        XCTAssertEqual(ZoneRouter.route(x: 0.50, y: 0.08, config: allEnabled), .slider(.bottom))
        XCTAssertEqual(ZoneRouter.route(x: 0.50, y: 0.13, config: allEnabled), .slider(.bottom))
    }

    func testBottomCornersPreferLeftAndRightSlidersOverBottom() {
        XCTAssertEqual(ZoneRouter.route(x: 0.05, y: 0.05, config: allEnabled), .slider(.left))
        XCTAssertEqual(ZoneRouter.route(x: 0.95, y: 0.05, config: allEnabled), .slider(.right))
    }

    func testCentreBand() {
        XCTAssertEqual(ZoneRouter.route(x: 0.50, y: 0.50, config: allEnabled), .centre)
        XCTAssertEqual(ZoneRouter.route(x: 0.20, y: 0.80, config: allEnabled), .centre)
    }

    func testDisabledSlidersFallBackToCentre() {
        let config = ZoneConfiguration(
            buttonsEnabled: true,
            leftSliderEnabled: false,
            rightSliderEnabled: false,
            bottomSliderEnabled: false,
            centreEnabled: true
        )
        XCTAssertEqual(ZoneRouter.route(x: 0.05, y: 0.50, config: config), .centre)
        XCTAssertEqual(ZoneRouter.route(x: 0.95, y: 0.50, config: config), .centre)
        XCTAssertEqual(ZoneRouter.route(x: 0.50, y: 0.05, config: config), .centre)
        XCTAssertEqual(ZoneRouter.route(x: 0.50, y: 0.90, config: config), .buttons)
    }

    func testBottomButtonsBand() {
        let config = ZoneConfiguration(
            buttonsEnabled: false,
            bottomButtonsEnabled: true,
            leftSliderEnabled: true,
            rightSliderEnabled: true,
            bottomSliderEnabled: false,
            centreEnabled: true
        )
        XCTAssertEqual(ZoneRouter.route(x: 0.50, y: 0.08, config: config), .bottomButtons)
        XCTAssertEqual(ZoneRouter.route(x: 0.05, y: 0.08, config: config), .slider(.left))
        XCTAssertEqual(ZoneRouter.route(x: 0.95, y: 0.08, config: config), .slider(.right))
        XCTAssertEqual(ZoneRouter.route(x: 0.50, y: 0.90, config: config), .centre)
    }

    func testAllDisabledReturnsIgnored() {
        let config = ZoneConfiguration(
            buttonsEnabled: false,
            leftSliderEnabled: false,
            rightSliderEnabled: false,
            bottomSliderEnabled: false,
            centreEnabled: false
        )
        XCTAssertEqual(ZoneRouter.route(x: 0.50, y: 0.50, config: config), .ignored)
        XCTAssertEqual(ZoneRouter.route(x: 0.05, y: 0.95, config: config), .ignored)
    }
}
