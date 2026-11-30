import Foundation
import XCTest
@testable import StorageCore

final class WindowRulesTests: XCTestCase {
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 875)

    func testTheSetSizeIsThePagesSmallestWithTheFrameRoundIt() {
        let s = WindowRules.smallest
        XCTAssertEqual(s, CGSize(width: 984, height: 680))
        XCTAssertEqual(WindowRules.form(s, full: false), .normal)
        XCTAssertEqual(WindowRules.form(CGSize(width: s.width - 1, height: s.height), full: false), .small)
        XCTAssertEqual(WindowRules.form(CGSize(width: 3000, height: s.height - 1), full: false), .small)
        XCTAssertEqual(WindowRules.form(WindowRules.normalSize, full: false), .normal)
    }

    func testFullScreenIsFullAtAnySize() {
        XCTAssertEqual(WindowRules.form(WindowRules.smallSize, full: true), .full)
        XCTAssertEqual(WindowRules.form(.zero, full: true), .full)
        XCTAssertEqual(WindowRules.form(.zero, full: false), .small)
    }

    func testTheSmallSizesAreSmall() {
        XCTAssertEqual(WindowRules.form(WindowRules.smallSize, full: false), .small)
        XCTAssertEqual(WindowRules.form(WindowRules.smallMin, full: false), .small)
        XCTAssertEqual(WindowRules.smallSize, CGSize(width: 300, height: 300))
    }

    func testTheFirstSmallFormKeepsTheTopLeftCorner() {
        let normal = CGRect(x: 100, y: 40, width: 1184, height: 800)
        let to = WindowRules.toward(.small, from: normal, kept: nil, screen: screen)
        XCTAssertEqual(to.size, WindowRules.smallSize)
        XCTAssertEqual(to.minX, normal.minX)
        XCTAssertEqual(to.maxY, normal.maxY)
    }

    func testAKeptPlaceOfTheRightFormIsUsed() {
        let normal = CGRect(x: 100, y: 40, width: 1184, height: 800)
        let place = CGRect(x: 900, y: 300, width: 320, height: 320)
        XCTAssertEqual(WindowRules.toward(.small, from: normal, kept: place, screen: screen), place)
        XCTAssertEqual(WindowRules.toward(.normal, from: place, kept: normal, screen: screen), normal)
    }

    func testAKeptFrameOfTheOtherFormIsNotUsed() {
        let normal = CGRect(x: 100, y: 40, width: 1184, height: 800)
        XCTAssertEqual(WindowRules.toward(.small, from: normal, kept: normal, screen: screen).size, WindowRules.smallSize)
        let small = CGRect(x: 10, y: 10, width: 300, height: 300)
        XCTAssertEqual(WindowRules.toward(.normal, from: small, kept: small, screen: screen).size, WindowRules.normalSize)
    }

    func testAJumpStaysOnTheScreen() {
        let small = CGRect(x: 1400, y: 10, width: 300, height: 300)
        let to = WindowRules.toward(.normal, from: small, kept: nil, screen: screen)
        XCTAssertTrue(screen.contains(to))
        XCTAssertEqual(to.width, WindowRules.normalSize.width)
        let tiny = CGRect(x: 0, y: 0, width: 800, height: 500)
        XCTAssertEqual(WindowRules.toward(.normal, from: small, kept: nil, screen: tiny), tiny)
    }

    func testDoubleClickFollowsTheMacsSetting() {
        XCTAssertEqual(WindowRules.doubleClick("Minimize", minimiseOld: false), .minimize)
        XCTAssertEqual(WindowRules.doubleClick("None", minimiseOld: true), .nothing)
        XCTAssertEqual(WindowRules.doubleClick("Maximize", minimiseOld: false), .fill)
        XCTAssertEqual(WindowRules.doubleClick("Fill", minimiseOld: true), .fill)
        XCTAssertEqual(WindowRules.doubleClick(nil, minimiseOld: true), .minimize)
        XCTAssertEqual(WindowRules.doubleClick(nil, minimiseOld: false), .fill)
    }

    func testNeedsSaysLowSpaceFirst() {
        let low = CapacityStatus.evaluate(total: 343_000_000_000, free: 20_000_000_000)
        let needs = WindowRules.needs(low, growing: 2)
        XCTAssertEqual(needs.pill, "Low space")
        XCTAssertTrue(needs.filled)
        XCTAssertEqual(needs.words, "2 growing fast")
        XCTAssertEqual(needs.tab, .growing)
        XCTAssertEqual(WindowRules.needs(low, growing: 0).words, "")
        XCTAssertEqual(WindowRules.needs(low, growing: 0).tab, .map)
    }

    func testNeedsSaysAlmostFullWhenCritical() {
        let full = CapacityStatus.evaluate(total: 343_000_000_000, free: 2_000_000_000)
        XCTAssertEqual(WindowRules.needs(full, growing: 0).pill, "Almost full")
    }

    func testNeedsSaysGrowingThenAllClear() {
        let fine = CapacityStatus.evaluate(total: 343_000_000_000, free: 200_000_000_000)
        XCTAssertEqual(WindowRules.needs(fine, growing: 1), .init(pill: nil, filled: false, words: "1 growing fast", tab: .growing))
        XCTAssertEqual(WindowRules.needs(fine, growing: 0), .init(pill: nil, filled: false, words: "All clear", tab: .map))
        XCTAssertEqual(WindowRules.needs(nil, growing: 0).words, "All clear")
        XCTAssertEqual(WindowRules.needs(nil, growing: 3).tab, .growing)
    }

    func testTheArcIsTheFreePart() {
        XCTAssertEqual(WindowRules.freeArc(CapacityStatus.evaluate(total: 100, free: 25)), 0.25, accuracy: 0.0001)
        XCTAssertEqual(WindowRules.freeArc(CapacityStatus.evaluate(total: 100, free: 0)), 0.01)
        XCTAssertEqual(WindowRules.freeArc(CapacityStatus.evaluate(total: 0, free: 0)), 0.01)
        XCTAssertEqual(WindowRules.freeArc(nil), 0.01)
        XCTAssertEqual(WindowRules.freeArc(CapacityStatus(total: 100, free: 300, level: .fine)), 1)
    }
}
