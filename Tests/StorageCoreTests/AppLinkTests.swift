import Foundation
import XCTest
@testable import StorageCore

final class AppLinkTests: XCTestCase {
    private func place(_ text: String) -> String? { AppLink.place(URL(string: text)!) }

    func testTheBrainLinkOpensForTheBrain() {
        XCTAssertEqual(AppLink.scheme, "clearance")
        XCTAssertEqual(place("clearance://settings/brain"), "brain")
        XCTAssertEqual(place("CLEARANCE://Settings/Brain/"), "brain")
    }

    func testTheSettingsLinkOpensSettings() {
        XCTAssertEqual(place("clearance://settings"), "settings")
        XCTAssertEqual(place("clearance://settings/"), "settings")
    }

    func testAnyOtherLinkOpensNothing() {
        XCTAssertNil(place("clearance://nowhere"))
        XCTAssertNil(place("clearance://settings/other"))
        XCTAssertNil(place("https://settings/brain"))
        XCTAssertNil(place("clearance:settings"))
    }
}
