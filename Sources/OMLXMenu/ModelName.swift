import Foundation

enum ModelName {
    /// Short name for people: "omlx/Qwen4-35B-A3B-UD-Q4_K_M-d7594cd9" -> "Qwen 4 35B".
    /// Everything behind the size (experts, compression, file format) is left out.
    static func friendly(_ name: String) -> String {
        let base = name.split(separator: "/").last.map(String.init) ?? name
        var words: [String] = []
        for part in base.split(whereSeparator: { "-_ ".contains($0) }).map(String.init) {
            if matches(part, "^[0-9]+([.][0-9]+)?[bBmM]$") {
                words.append(part.uppercased())
                break
            }
            if matches(part, "^(UD|GGUF|MLX|FP8|FP16|BF16|NVFP4|MTP|[0-9]+bit|I?Q[0-9].*|oQ.*|[0-9a-f]{8})$") { break }
            // "Qwen4" -> "Qwen 4", while names such as "o1" stay as they are.
            words.append(part.replacingOccurrences(of: "^([A-Za-z]{2,})([0-9]+([.][0-9]+)?)$", with: "$1 $2", options: .regularExpression))
        }
        guard let first = words.first else { return base }
        words[0] = first.prefix(1).uppercased() + first.dropFirst()
        return words.joined(separator: " ")
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }
}
