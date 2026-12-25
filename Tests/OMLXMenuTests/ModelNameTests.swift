import XCTest
@testable import OMLXMenu

final class ModelNameTests: XCTestCase {
    func testKeepsNameAndSizeOnly() {
        XCTAssertEqual(ModelName.friendly("Qwen4-35B-A3B-UD-Q4_K_M"), "Qwen 4 35B")
        XCTAssertEqual(ModelName.friendly("gemma-3-27b-it-4bit"), "Gemma 3 27B")
        XCTAssertEqual(ModelName.friendly("Muse-Glimmer-1.5-30B-GGUF"), "Muse Glimmer 1.5 30B")
    }

    func testDropsServerPrefixAndHash() {
        XCTAssertEqual(ModelName.friendly("omlx/Qwen4-35B-A3B-UD-Q4_K_M-d7594cd9"), "Qwen 4 35B")
    }

    func testModelWithoutSize() {
        XCTAssertEqual(ModelName.friendly("Qwen3.8-Flash-Next-UD-Q4_K_XL"), "Qwen 3.8 Flash Next")
    }

    func testUnknownNamesStayReadable() {
        XCTAssertEqual(ModelName.friendly("mymodel"), "Mymodel")
        XCTAssertEqual(ModelName.friendly(""), "")
    }
}
