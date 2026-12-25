import XCTest
@testable import OMLXMenu

final class ProcessEntryTests: XCTestCase {
    private let processes = ProcessEntry.parse("""
        1     0 /sbin/launchd
      100     1 omlx-server
      200   100 /bin/sh -c watch splash-watchdog 100 splash serve
      300   200 python -u -P -m server.server model
      400   300 /opt/homebrew/bin/splash serve-native model
      500     1 python -u -P -m server.server my-own-model
      600   500 /opt/homebrew/bin/splash serve-native my-own-model
    """)

    func testParsesPaddedLines() {
        XCTAssertEqual(processes.count, 7)
        XCTAssertEqual(processes[1], ProcessEntry(pid: 100, parent: 1, arguments: "omlx-server"))
    }

    func testTreeContainsEverythingOMLXStarted() {
        XCTAssertEqual(Set(ProcessEntry.oMLXTree(in: processes).map(\.pid)), [100, 200, 300, 400])
    }

    /// Stopping oMLX must never stop a Splash server the user started.
    func testSeparateSplashServerIsLeftAlone() {
        let engines = ProcessEntry.oMLXTree(in: processes).filter(\.isEngine).map(\.pid)
        XCTAssertEqual(Set(engines), [300, 400])
    }

    func testNoServer() {
        XCTAssertTrue(ProcessEntry.oMLXTree(in: []).isEmpty)
    }
}
