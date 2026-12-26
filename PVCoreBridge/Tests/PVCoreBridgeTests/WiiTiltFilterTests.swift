import CoreGraphics
import simd
import XCTest
@testable import PVCoreBridge

final class WiiTiltFilterTests: XCTestCase {
    func testFaceUpAndOffAreNeutral() {
        var filter = WiiTiltFilter()
        XCTAssertEqual(filter.update(gravity: SIMD3(0, 0, -1), mode: .upright), .zero)
        XCTAssertEqual(filter.update(gravity: SIMD3(1, 0, 0), mode: .off), .zero)
    }

    func testSidewaysRotatesTheAxes() {
        var filter = WiiTiltFilter()
        let gravity = SIMD3<Double>(1, 0, 0)
        for _ in 0..<30 { _ = filter.update(gravity: gravity, mode: .upright) }
        let upright = filter.update(gravity: gravity, mode: .upright)
        let sideways = filter.update(gravity: gravity, mode: .sideways)
        XCTAssertEqual(upright.x, 1)
        XCTAssertEqual(upright.y, 0)
        XCTAssertEqual(sideways.x, 0)
        XCTAssertEqual(sideways.y, -1)
    }

    /// Gravity for a pad rolled right side down by `degrees`.
    private func rolled(_ degrees: Double) -> SIMD3<Double> {
        let angle = degrees * .pi / 180
        return SIMD3(sin(angle), 0, -cos(angle))
    }

    private func settledRoll(_ filter: inout WiiTiltFilter, degrees: Double) -> Double {
        for _ in 0..<200 { _ = filter.update(gravity: rolled(degrees), mode: .upright) }
        return filter.update(gravity: rolled(degrees), mode: .upright).x
    }

    func testSensitivityScalesTheTilt() {
        var normal = WiiTiltFilter()
        var doubled = WiiTiltFilter(sensitivity: 2)
        var halved = WiiTiltFilter(sensitivity: 0.5)
        let base = settledRoll(&normal, degrees: 15)
        XCTAssertGreaterThan(base, 0)
        XCTAssertEqual(settledRoll(&doubled, degrees: 15), base * 2, accuracy: 1e-6)
        XCTAssertEqual(settledRoll(&halved, degrees: 15), base / 2, accuracy: 1e-6)
        XCTAssertEqual(settledRoll(&doubled, degrees: 40), 1)
    }

    func testSensitivityIsClamped() {
        XCTAssertEqual(WiiTiltFilter(sensitivity: 10).sensitivity, WiiTiltFilter.sensitivityRange.upperBound)
        var filter = WiiTiltFilter()
        filter.sensitivity = 0
        XCTAssertEqual(filter.sensitivity, WiiTiltFilter.sensitivityRange.lowerBound)
    }

    func testInvertFlipsBothAxes() {
        var normal = WiiTiltFilter()
        var inverted = WiiTiltFilter(isInverted: true)
        let gravity = simd_normalize(SIMD3<Double>(0.3, -0.2, -1))
        var plain = CGPoint.zero
        var flipped = CGPoint.zero
        for _ in 0..<200 {
            plain = normal.update(gravity: gravity, mode: .upright)
            flipped = inverted.update(gravity: gravity, mode: .upright)
        }
        XCTAssertNotEqual(plain.x, 0)
        XCTAssertNotEqual(plain.y, 0)
        XCTAssertEqual(flipped.x, -plain.x)
        XCTAssertEqual(flipped.y, -plain.y)
        XCTAssertEqual(inverted.update(gravity: SIMD3(1, 0, 0), mode: .off), .zero)
    }

    func testStrongAccelerationDoesNotChangeTilt() {
        var filter = WiiTiltFilter()
        let settled = filter.update(gravity: SIMD3(1, 0, 0), mode: .upright)
        XCTAssertEqual(filter.update(gravity: SIMD3(0, 3, 0), mode: .upright), settled)
    }

    func testAutomaticFollowsTheGameAndExplicitModesDoNot() {
        XCTAssertEqual(WiiTiltMode.automatic.resolved(for: .notTilted), .off)
        XCTAssertEqual(WiiTiltMode.automatic.resolved(for: .upright), .upright)
        XCTAssertEqual(WiiTiltMode.automatic.resolved(for: .sideways), .sideways)
        XCTAssertEqual(WiiTiltMode.off.resolved(for: .sideways), .off)
        XCTAssertEqual(WiiTiltMode.upright.resolved(for: .sideways), .upright)
    }

    func testUnresolvedAutomaticIsNeutral() {
        var filter = WiiTiltFilter()
        XCTAssertEqual(filter.update(gravity: SIMD3(1, 0, 0), mode: .automatic), .zero)
    }

    // MARK: - Phone as the tilt source

    func testPhoneHeldStraightIsLevelHoweverFarItLeansBack() {
        let upright = WiiTiltFilter.padGravity(deviceGravity: SIMD3(-1, 0, 0), screen: .landscapeRight)
        let reclined = WiiTiltFilter.padGravity(deviceGravity: SIMD3(-0.7, 0, -0.714), screen: .landscapeRight)
        let flat = WiiTiltFilter.padGravity(deviceGravity: SIMD3(0, 0, -1), screen: .landscapeRight)
        for gravity in [upright, reclined, flat] {
            XCTAssertEqual(gravity.x, 0, accuracy: 1e-9)
            XCTAssertEqual(gravity.y, 0)
            XCTAssertEqual(gravity.z, -1, accuracy: 1e-9)
        }
    }

    /// Landscape right: the device's top edge points left, so the screen's right is device -y.
    func testTurningThePhoneLikeAWheelRollsThePad() {
        let rightDown = WiiTiltFilter.padGravity(deviceGravity: SIMD3(-0.866, -0.5, 0), screen: .landscapeRight)
        XCTAssertEqual(rightDown.x, 0.5, accuracy: 1e-3)
        let leftDown = WiiTiltFilter.padGravity(deviceGravity: SIMD3(-0.866, 0.5, 0), screen: .landscapeRight)
        XCTAssertEqual(leftDown.x, -0.5, accuracy: 1e-3)
        // The same turn of the hands in the other landscape.
        let flipped = WiiTiltFilter.padGravity(deviceGravity: SIMD3(0.866, 0.5, 0), screen: .landscapeLeft)
        XCTAssertEqual(flipped.x, 0.5, accuracy: 1e-3)
        let portrait = WiiTiltFilter.padGravity(deviceGravity: SIMD3(0.5, -0.866, 0), screen: .portrait)
        XCTAssertEqual(portrait.x, 0.5, accuracy: 1e-3)
        XCTAssertEqual(simd_length(rightDown), 1, accuracy: 1e-9)
    }

    func testNoGravityIsLevel() {
        XCTAssertEqual(WiiTiltFilter.padGravity(deviceGravity: .zero, screen: .portrait), SIMD3(0, 0, -1))
    }

    // MARK: - Accelerometer reading

    func testLevelRemoteReadsOneGOutOfItsFace() {
        XCTAssertEqual(WiiRemoteAcceleration.reading(roll: 0, pitch: 0), WiiRemoteAcceleration.level)
        XCTAssertEqual(WiiRemoteAcceleration.reading(roll: .nan, pitch: .infinity), WiiRemoteAcceleration.level)
    }

    func testTiltKeepsOneGAndLeansTheRightWay() {
        let rightDown = WiiRemoteAcceleration.reading(roll: 0.5, pitch: 0)
        XCTAssertEqual(simd_length(rightDown), WiiRemoteAcceleration.standardGravity, accuracy: 1e-9)
        // Right side down: the remote's left is the high side.
        XCTAssertGreaterThan(rightDown.x, 0)
        XCTAssertEqual(rightDown.y, 0)
        XCTAssertEqual(atan2(rightDown.x, rightDown.z), WiiRemoteAcceleration.fullTiltAngle / 2, accuracy: 1e-9)

        let frontDown = WiiRemoteAcceleration.reading(roll: 0, pitch: 1)
        // Front down: the remote's back is the high side.
        XCTAssertGreaterThan(frontDown.y, 0)
        XCTAssertEqual(atan2(frontDown.y, frontDown.z), WiiRemoteAcceleration.fullTiltAngle, accuracy: 1e-9)
        XCTAssertEqual(WiiRemoteAcceleration.reading(roll: 0, pitch: 4), frontDown)
    }

    /// The sideways remote's front end is at the player's left, so the pad's right side going
    /// down lifts the remote's front: its back (y) reads negative.
    func testSidewaysPadRollPitchesTheRemoteBack() {
        var filter = WiiTiltFilter()
        var axes = CGPoint.zero
        for _ in 0..<60 { axes = filter.update(gravity: SIMD3(0.5, 0, -0.866), mode: .sideways) }
        let reading = WiiRemoteAcceleration.reading(roll: axes.x, pitch: axes.y)
        XCTAssertEqual(reading.x, 0, accuracy: 1e-9)
        XCTAssertLessThan(reading.y, 0)
    }
}
