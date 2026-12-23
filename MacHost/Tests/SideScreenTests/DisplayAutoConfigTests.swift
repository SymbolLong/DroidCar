import XCTest
@testable import SideScreen

final class DisplayAutoConfigTests: XCTestCase {
    func testFullHDTabletUsesNative1To1() {
        let rec = DisplayAutoConfig.recommended(panelWidth: 1920, panelHeight: 1200)
        XCTAssertEqual(rec?.resolution, "1920x1200")
        XCTAssertEqual(rec?.hiDPI, false)
        XCTAssertEqual(rec?.physicalWidth, 1920)
        XCTAssertEqual(rec?.physicalHeight, 1200)
    }

    func testPortraitPanelDimensionsNormalizeToLandscape() {
        let rec = DisplayAutoConfig.recommended(panelWidth: 1200, panelHeight: 1920)
        XCTAssertEqual(rec?.resolution, "1920x1200")
        XCTAssertEqual(rec?.hiDPI, false)
    }

    func testWideMidRangeTabletUsesNative1To1() {
        let rec = DisplayAutoConfig.recommended(panelWidth: 2000, panelHeight: 1200)
        XCTAssertEqual(rec?.resolution, "2000x1200")
        XCTAssertEqual(rec?.hiDPI, false)
    }

    func testHighRes2560TabletUsesRetinaHiDPI() {
        let rec = DisplayAutoConfig.recommended(panelWidth: 2560, panelHeight: 1600)
        XCTAssertEqual(rec?.resolution, "1280x800")
        XCTAssertEqual(rec?.hiDPI, true)
        XCTAssertEqual(rec?.physicalWidth, 2560)
        XCTAssertEqual(rec?.physicalHeight, 1600)
    }

    func testHighRes2800TabletUsesEvenRetinaHiDPI() {
        let rec = DisplayAutoConfig.recommended(panelWidth: 2800, panelHeight: 1752)
        XCTAssertEqual(rec?.resolution, "1400x876")
        XCTAssertEqual(rec?.hiDPI, true)
        XCTAssertEqual(rec?.physicalWidth, 2800)
        XCTAssertEqual(rec?.physicalHeight, 1752)
    }

    func test4KDisplayUses1080pRetinaHiDPI() {
        let rec = DisplayAutoConfig.recommended(panelWidth: 3840, panelHeight: 2160)
        XCTAssertEqual(rec?.resolution, "1920x1080")
        XCTAssertEqual(rec?.hiDPI, true)
        XCTAssertEqual(rec?.physicalWidth, 3840)
        XCTAssertEqual(rec?.physicalHeight, 2160)
    }

    func testInvalidZeroDimensionsReturnNil() {
        XCTAssertNil(DisplayAutoConfig.recommended(panelWidth: 0, panelHeight: 1200))
        XCTAssertNil(DisplayAutoConfig.recommended(panelWidth: 1920, panelHeight: -1))
    }
}
