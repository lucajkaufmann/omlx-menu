import XCTest
@testable import OMLXMenu

final class ThroughputLogTests: XCTestCase {
    private let reply = "2026-12-25 02:17:31,983 - omlx.server - INFO - [-] - Chat completion: model=Qwen4-35B-A3B-UD-Q4_K_M, "
        + "49 tokens in 0.65s (126.0 tok/s), prompt: 496, finish_reason=stop, max_tokens=32768, request_max_tokens=None"

    func testStreamedReply() throws {
        let line = reply + ", stream_model_ttft=0.26s, stream_visible_ttft=0.26s"
        let sample = try XCTUnwrap(ThroughputLog.sample(from: line[...]))
        XCTAssertEqual(sample.modelName, "Qwen4-35B-A3B-UD-Q4_K_M")
        XCTAssertEqual(sample.tokensPerSecond, 126)
        XCTAssertEqual(sample.promptTokens, 496)
        XCTAssertEqual(sample.timeToFirstTokenSeconds, 0.26)
    }

    func testReplyWithoutStreamingCountsToo() throws {
        let sample = try XCTUnwrap(ThroughputLog.sample(from: reply[...]))
        XCTAssertEqual(sample.tokensPerSecond, 126)
        XCTAssertNil(sample.timeToFirstTokenSeconds)
    }

    func testOtherLinesAreIgnored() {
        XCTAssertNil(ThroughputLog.sample(from: "2026-12-25 02:24:44,312 - omlx.model_discovery - INFO - Found LoRA adapter"))
        XCTAssertNil(ThroughputLog.sample(from: "Chat completion: cut off"))
    }
}
