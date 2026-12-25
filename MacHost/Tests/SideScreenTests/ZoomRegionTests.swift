import XCTest
@testable import SideScreen

final class ZoomRegionTests: XCTestCase {
    func testWireCoordinatesAreDesktopPoints() {
        let packet = Data([0,0,0,7, 62,128,0,0, 63,0,0,0, 63,0,0,0])
        let region = ZoomRegion.parse(packet)
        XCTAssertEqual(region?.id, 7)
        XCTAssertEqual(region?.rect(in: CGSize(width: 2400, height: 1080)),
                       CGRect(x: 600, y: 540, width: 1200, height: 540))
        XCTAssertNil(ZoomRegion.parse(packet.dropLast()))
        XCTAssertNil(ZoomRegion.parse(Data(count: 16)))
        for index in [4, 8, 12] {
            var invalid = packet
            invalid[index] = 0x7f
            invalid[index + 1] = 0xff
            XCTAssertNil(ZoomRegion.parse(invalid))
        }
    }
}
