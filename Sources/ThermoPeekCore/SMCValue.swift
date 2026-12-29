import Foundation

/// Four-character SMC names, such as "Tp01", packed the way the SMC wants them.
enum FourCharCode {
    static func pack(_ text: String) -> UInt32? {
        let bytes = Array(text.utf8)
        return bytes.count == 4 ? bytes.reduce(0) { $0 << 8 | UInt32($1) } : nil
    }

    static func unpack(_ code: UInt32) -> String {
        String(decoding: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: code >> $0) }, as: UTF8.self)
    }
}

/// Turns the raw bytes of an SMC key into a number.
enum SMCValue {
    /// Returns nil for unknown types and short data. A float can be NaN: callers check the range. Everything is big-endian except "flt ".
    static func decode(type: String, bytes: [UInt8]) -> Double? {
        func bigEndian(_ count: Int) -> UInt32? {
            bytes.count >= count ? bytes.prefix(count).reduce(0) { $0 << 8 | UInt32($1) } : nil
        }
        switch type {
        case "flt ":
            guard bytes.count >= 4 else { return nil }
            return Double(Float(bitPattern: bytes.prefix(4).reversed().reduce(0) { $0 << 8 | UInt32($1) }))
        case "fpe2": return bigEndian(2).map { Double($0) / 4 }
        case "sp78": return bigEndian(2).map { Double(Int16(truncatingIfNeeded: $0)) / 256 }
        case "ui8 ": return bigEndian(1).map(Double.init)
        case "ui16": return bigEndian(2).map(Double.init)
        case "ui32": return bigEndian(4).map(Double.init)
        default: return nil
        }
    }
}
