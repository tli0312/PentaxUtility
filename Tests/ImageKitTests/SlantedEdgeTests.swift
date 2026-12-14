import Foundation
@testable import ImageKit

/// The share of a Gaussian blur's light on the far side of `z` sigmas.
private func phi(_ z: Double) -> Double { 0.5 * (1 + erf(z / 2.squareRoot())) }

/// A straight edge leaning `degrees`, blurred by `sigma` pixels, from `low`
/// on the left (or top) to `high`.
private func edge(size n: Int, degrees: Double, sigma: Double, vertical: Bool = true,
                  low: Double = 0.05, high: Double = 0.8) -> [Float] {
    let t = tan(degrees * Double.pi / 180), c = cos(degrees * Double.pi / 180)
    var out = [Float](repeating: 0, count: n * n)
    let mid = Double(n) / 2
    for y in 0..<n {
        for x in 0..<n {
            let along = vertical ? Double(y) : Double(x)
            let across = vertical ? Double(x) : Double(y)
            let d = (across - (mid + t * (along - mid))) * c
            out[y * n + x] = Float(low + (high - low) * phi(d / sigma))
        }
    }
    return out
}

/// A dark square turned `degrees` on white, blurred by `sigma` pixels.
private func square(width: Int, height: Int, side: Double, degrees: Double, sigma: Double) -> [Float] {
    let c = cos(degrees * Double.pi / 180), s = sin(degrees * Double.pi / 180)
    var out = [Float](repeating: 0, count: width * height)
    for y in 0..<height {
        for x in 0..<width {
            let dx = Double(x) - Double(width) / 2, dy = Double(y) - Double(height) / 2
            let u = dx * c + dy * s, v = -dx * s + dy * c
            let inside = (phi((u + side / 2) / sigma) - phi((u - side / 2) / sigma))
                * (phi((v + side / 2) / sigma) - phi((v - side / 2) / sigma))
            out[y * width + x] = Float(0.8 - 0.77 * inside)
        }
    }
    return out
}

/// MTF50 of a Gaussian blur of `sigma` pixels: √(ln 2 / 2π²) / sigma.
private func expected(_ sigma: Double) -> Double { (log(2) / (2 * Double.pi * Double.pi)).squareRoot() / sigma }

final class SlantedEdgeTests: XCTestCase {
    func testMeasuresAKnownBlur() {
        for sigma in [0.7, 1.0, 1.6] {
            let n = 64
            let window = edge(size: n, degrees: 5, sigma: sigma)
            let result = SlantedEdge.measure(window, width: n, height: n, x: 0, y: 0, size: n, vertical: true)
            XCTAssertTrue(result != nil, "an edge at sigma \(sigma)")
            if let result {
                XCTAssertTrue(abs(result.mtf50 - expected(sigma)) < 0.012, "sigma \(sigma): \(result.mtf50) vs \(expected(sigma))")
                XCTAssertTrue(abs(result.angle - 5) < 0.2)
                XCTAssertTrue(result.vertical)
            }
        }
    }

    func testSharperEdgeScoresHigher() {
        let n = 64
        let sharp = SlantedEdge.measure(edge(size: n, degrees: 4, sigma: 0.8), width: n, height: n, x: 0, y: 0, size: n, vertical: true)
        let soft = SlantedEdge.measure(edge(size: n, degrees: 4, sigma: 2.0), width: n, height: n, x: 0, y: 0, size: n, vertical: true)
        XCTAssertTrue((sharp?.mtf50 ?? 0) > (soft?.mtf50 ?? 1) * 2)
    }

    func testEdgeRunningAcrossAndDarkToLight() {
        let n = 64
        let across = edge(size: n, degrees: -6, sigma: 1, vertical: false, low: 0.8, high: 0.05)
        XCTAssertNil(SlantedEdge.measure(across, width: n, height: n, x: 0, y: 0, size: n, vertical: true))
        let result = SlantedEdge.measure(across, width: n, height: n, x: 0, y: 0, size: n, vertical: false)
        XCTAssertTrue(abs((result?.mtf50 ?? 0) - expected(1)) < 0.012)
        XCTAssertFalse(result?.vertical ?? true)
    }

    func testRejectsStraightTwoEdgedAndFlatWindows() {
        let n = 64
        // Exactly upright: too little lean to sample finely.
        XCTAssertNil(SlantedEdge.measure(edge(size: n, degrees: 0, sigma: 1), width: n, height: n, x: 0, y: 0, size: n, vertical: true))
        // A dark bar: two edges in one window.
        var bar = [Float](repeating: 0.8, count: n * n)
        for y in 0..<n { for x in 0..<n where x > 24 + y / 12 && x < 40 + y / 12 { bar[y * n + x] = 0.05 } }
        XCTAssertNil(SlantedEdge.measure(bar, width: n, height: n, x: 0, y: 0, size: n, vertical: true))
        let flat = [Float](repeating: 0.5, count: n * n)
        XCTAssertNil(SlantedEdge.measure(flat, width: n, height: n, x: 0, y: 0, size: n, vertical: true))
        // A window that doesn't fit inside the picture.
        XCTAssertNil(SlantedEdge.measure(flat, width: n, height: n, x: 10, y: 0, size: n, vertical: true))
    }

    func testFindsBothEdgesOfATurnedSquare() {
        let width = 300, height = 300
        let picture = square(width: width, height: height, side: 150, degrees: 5, sigma: 1)
        let found = SlantedEdge.bestEdges(picture, width: width, height: height, size: 64)
        XCTAssertTrue(found.vertical != nil)
        XCTAssertTrue(found.horizontal != nil)
        XCTAssertTrue(abs((found.vertical?.mtf50 ?? 0) - expected(1)) < 0.015)
        XCTAssertTrue(abs((found.horizontal?.mtf50 ?? 0) - expected(1)) < 0.015)
        let empty = SlantedEdge.bestEdges([Float](repeating: 0.4, count: 100 * 100), width: 100, height: 100, size: 64)
        XCTAssertNil(empty.vertical)
        XCTAssertNil(empty.horizontal)
    }

    func testLinearLuma() {
        let rgba: [UInt8] = [255, 255, 255, 255, 0, 0, 0, 255, 128, 128, 128, 255]
        let luma = SlantedEdge.linearLuma(rgba: rgba, width: 3, height: 1)
        XCTAssertTrue(abs(luma[0] - 1) < 0.001)
        XCTAssertEqual(luma[1], 0)
        XCTAssertTrue(abs(luma[2] - 0.2158) < 0.002)
    }

    func testZonesAndFalloff() {
        XCTAssertEqual(LensZone.allCases.count, 9)
        XCTAssertEqual(LensZone.allCases.filter { $0.ring == .corner }.count, 4)
        XCTAssertEqual(LensZone.allCases.filter { $0.ring == .middle }.count, 4)
        XCTAssertEqual(LensZone.falloff(centre: 0.4, value: 0.2), -1)
        XCTAssertEqual(LensZone.falloff(centre: 0.4, value: 0.4), 0)
        XCTAssertNil(LensZone.falloff(centre: 0, value: 0.2))
    }

    func testFocusStackPlan() {
        XCTAssertEqual(FocusStackPlan.moves(0), [])
        XCTAssertEqual(FocusStackPlan.moves(5), [5])
        XCTAssertEqual(FocusStackPlan.moves(16), [6, 5, 5])
        XCTAssertEqual(FocusStackPlan.moves(8), [4, 4])
        XCTAssertEqual(FocusStackPlan.moves(-15), [-5, -5, -5])
        XCTAssertEqual(FocusStackPlan.moves(7), [7])
        XCTAssertEqual(FocusStackPlan.moves(-14), [-7, -7])
        XCTAssertEqual(FocusStackPlan.shots(range: 30, step: 3), 11)
        XCTAssertEqual(FocusStackPlan.shots(range: -31, step: 3), 12)
        XCTAssertEqual(FocusStackPlan.shots(range: 2, step: 5), 2)
        XCTAssertEqual(FocusStackPlan.shots(range: 10, step: 0), 1)
    }

    func testFocusStackGapsUseTheSameCommands() {
        XCTAssertEqual(FocusStackPlan.shotStep(3, sign: 1), [3])
        XCTAssertEqual(FocusStackPlan.shotStep(3, sign: -1), [-3])
        XCTAssertEqual(FocusStackPlan.shotStep(10, sign: -1), [-5, -5])
        XCTAssertEqual(FocusStackPlan.shotStep(0, sign: 1), [])
        // Take-up: against the series first, then with it, ending the way it runs.
        XCTAssertEqual(FocusStackPlan.takeUp(3, sign: 1), [-3, 3])
        XCTAssertEqual(FocusStackPlan.takeUp(4, sign: -1), [4, -4])
        // Going back repeats each gap's own commands, not one long move.
        XCTAssertEqual(FocusStackPlan.back(3, sign: 1, gaps: 3), [-3, -3, -3])
        XCTAssertEqual(FocusStackPlan.back(9, sign: -1, gaps: 2), [5, 4, 5, 4])
        XCTAssertEqual(FocusStackPlan.back(3, sign: 1, gaps: 0), [])
    }

    func testFocusGapCheckVerdicts() {
        let held = FocusGapCheck(beforeMove: 10, afterMove: 7, afterShot: 7.2)
        XCTAssertTrue(held.moveShowed)
        XCTAssertFalse(held.cameBack)
        let back = FocusGapCheck(beforeMove: 10, afterMove: 7, afterShot: 9.8)
        XCTAssertTrue(back.cameBack)
        let still = FocusGapCheck(beforeMove: 10, afterMove: 10.05, afterShot: 9.98)
        // A real KP gap: 5.24 to 5.00, the same after the shot.
        XCTAssertFalse(FocusGapCheck(beforeMove: 5.24, afterMove: 5.00, afterShot: 5.01).cameBack)
        XCTAssertTrue(FocusGapCheck(beforeMove: 5.24, afterMove: 5.00, afterShot: 5.01).moveShowed)
        XCTAssertFalse(still.moveShowed)
        XCTAssertFalse(still.cameBack)
        XCTAssertEqual(FocusGapCheck.verdict([held, held, held]), .held)
        XCTAssertEqual(FocusGapCheck.verdict([back, back, held]), .cameBack)
        XCTAssertEqual(FocusGapCheck.verdict([still, still, still, still]), .noVisibleMove)
        XCTAssertEqual(FocusGapCheck.verdict([held]), .unclear)
    }

    func testMeasuresAnUnderexposedEdge() {
        // Five stops under: paper at 0.025 and the squares at 0.0016.
        let n = 64
        let dark = edge(size: n, degrees: 5, sigma: 1, low: 0.05 / 32, high: 0.8 / 32)
        let result = SlantedEdge.measure(dark, width: n, height: n, x: 0, y: 0, size: n, vertical: true)
        XCTAssertTrue(abs((result?.mtf50 ?? 0) - expected(1)) < 0.012)
        // A faint ripple on bright paper is still not an edge.
        let faint = edge(size: n, degrees: 5, sigma: 1, low: 0.7, high: 0.8)
        XCTAssertNil(SlantedEdge.measure(faint, width: n, height: n, x: 0, y: 0, size: n, vertical: true))
    }
}

