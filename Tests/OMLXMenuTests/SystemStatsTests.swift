import XCTest
@testable import OMLXMenu

final class SystemStatsTests: XCTestCase {
    func testLoadBetweenTwoSamples() throws {
        let before = [SystemStats.CPUTicks(user: 100, system: 50, idle: 850, nice: 0), .init(user: 0, system: 0, idle: 0, nice: 0)]
        let after = [SystemStats.CPUTicks(user: 150, system: 75, idle: 875, nice: 0), .init(user: 0, system: 0, idle: 100, nice: 0)]
        let cpu = try XCTUnwrap(SystemStats.cpu(from: before, to: after))
        XCTAssertEqual(cpu.corePercents, [75, 0])
        XCTAssertEqual(cpu.userPercent, 25)
        XCTAssertEqual(cpu.totalPercent, 38)
    }

    func testCountersMayWrapAround() throws {
        let before = [SystemStats.CPUTicks(user: .max, system: 0, idle: 0, nice: 0)]
        let after = [SystemStats.CPUTicks(user: 49, system: 0, idle: 50, nice: 0)]
        XCTAssertEqual(try XCTUnwrap(SystemStats.cpu(from: before, to: after)).totalPercent, 50)
    }

    func testNoTimePassed() {
        let ticks = [SystemStats.CPUTicks(user: 1, system: 1, idle: 1, nice: 1)]
        XCTAssertNil(SystemStats.cpu(from: ticks, to: ticks))
        XCTAssertNil(SystemStats.cpu(from: [], to: ticks))
    }

    func testMemoryOfThisMac() throws {
        let memory = try XCTUnwrap(SystemStats.memory())
        XCTAssertGreaterThan(memory.usedBytes, 0)
        XCTAssertLessThanOrEqual(memory.usedPercent, 100)
    }
}
