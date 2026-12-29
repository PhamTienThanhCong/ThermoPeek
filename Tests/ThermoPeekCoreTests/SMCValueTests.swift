import Testing
@testable import ThermoPeekCore

struct SMCValueTests {
    @Test(arguments: [
        ("flt ", [0x00, 0x00, 0x51, 0x42], 52.25), // little-endian, unlike all the others
        ("fpe2", [0x21, 0x98], 2150),
        ("sp78", [0x34, 0x40], 52.25),
        ("sp78", [0xF6, 0x80], -9.5),
        ("ui8 ", [0x02], 2),
        ("ui16", [0x08, 0x66], 2150),
        ("ui32", [0x00, 0x00, 0x08, 0x52], 2130),
    ] as [(String, [UInt8], Double)])
    func decodes(type: String, bytes: [UInt8], expected: Double) {
        #expect(SMCValue.decode(type: type, bytes: bytes) == expected)
    }

    @Test func rejectsShortAndUnknownData() {
        #expect(SMCValue.decode(type: "flt ", bytes: [0, 0, 0]) == nil)
        #expect(SMCValue.decode(type: "sp78", bytes: [1]) == nil)
        #expect(SMCValue.decode(type: "ui32", bytes: [1, 2]) == nil)
        #expect(SMCValue.decode(type: "ui8 ", bytes: []) == nil)
        #expect(SMCValue.decode(type: "ch8*", bytes: [65, 66, 67, 68]) == nil)
    }

    @Test func packsKeyNames() {
        #expect(FourCharCode.pack("Tp01") == 0x5470_3031)
        #expect(FourCharCode.unpack(0x5470_3031) == "Tp01")
        #expect(FourCharCode.pack("Tp1") == nil)
        #expect(FourCharCode.pack("Tp01x") == nil)
    }
}
