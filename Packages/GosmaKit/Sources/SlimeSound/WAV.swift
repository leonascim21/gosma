import Foundation

/// 16-bit mono PCM, the plainest thing iOS plays.
public enum WAV {
    static let headerSize = 44

    public static func encode(_ samples: [Double]) -> Data {
        let pcm = samples.map { Int16(($0 * 32_767).rounded()) }
        let rate = UInt32(Track.rate), size = UInt32(pcm.count * 2)
        var data = Data()
        func append(_ text: String) { data.append(contentsOf: text.utf8) }
        func append(_ value: some FixedWidthInteger) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        append("RIFF"); append(UInt32(headerSize) - 8 + size); append("WAVE")
        append("fmt "); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(rate); append(rate * 2); append(UInt16(2)); append(UInt16(16))
        append("data"); append(size)
        pcm.forEach { append($0) }
        return data
    }
}
