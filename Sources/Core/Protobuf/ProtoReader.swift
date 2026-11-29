import Foundation

/// Wire types of the protobuf encoding.
enum WireType: UInt64 {
    case varint = 0
    case fixed64 = 1
    case lengthDelimited = 2
    case startGroup = 3
    case endGroup = 4
    case fixed32 = 5
}

/// Reads protobuf wire format out of a byte array. Field numbers are the ones declared in
/// Oolong's core/network/src/main/proto; unknown fields are skipped, as a newer server expects.
struct ProtoReader {
    let bytes: [UInt8]
    private(set) var pos: Int

    init(_ bytes: [UInt8], pos: Int = 0) {
        self.bytes = bytes
        self.pos = pos
    }

    var isAtEnd: Bool { pos >= bytes.count }

    /// The next field, or nil at the end of the message.
    mutating func nextTag() -> (field: Int, wire: WireType)? {
        if isAtEnd { return nil }
        let tag = readVarint()
        let field = Int(tag >> 3)
        guard let wire = WireType(rawValue: tag & 0x7) else { return nil }
        return (field, wire)
    }

    mutating func readVarint() -> UInt64 {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        while pos < bytes.count {
            let byte = bytes[pos]
            pos += 1
            if shift < 64 {
                result |= UInt64(byte & 0x7F) << shift
            }
            if byte & 0x80 == 0 { break }
            shift += 7
        }
        return result
    }

    mutating func readFixed32() -> UInt32 {
        var value: UInt32 = 0
        for i in 0..<4 {
            let byte = pos < bytes.count ? bytes[pos] : 0
            pos += 1
            value |= UInt32(byte) << (8 * UInt32(i))
        }
        return value
    }

    mutating func readFixed64() -> UInt64 {
        var value: UInt64 = 0
        for i in 0..<8 {
            let byte = pos < bytes.count ? bytes[pos] : 0
            pos += 1
            value |= UInt64(byte) << (8 * UInt64(i))
        }
        return value
    }

    mutating func readBytes() -> [UInt8] {
        let length = Int(readVarint())
        if length <= 0 { return [] }
        let end = min(pos + length, bytes.count)
        let slice = Array(bytes[pos..<end])
        pos = end
        return slice
    }

    mutating func readString() -> String { String(decoding: readBytes(), as: UTF8.self) }
    mutating func readInt32() -> Int32 { Int32(truncatingIfNeeded: readVarint()) }
    mutating func readUInt32() -> UInt32 { UInt32(truncatingIfNeeded: readVarint()) }
    mutating func readInt64() -> Int64 { Int64(bitPattern: readVarint()) }
    mutating func readUInt64() -> UInt64 { readVarint() }
    mutating func readDouble() -> Double { Double(bitPattern: readFixed64()) }
    mutating func readFloat() -> Float { Float(bitPattern: readFixed32()) }
    mutating func readBool() -> Bool { readVarint() != 0 }

    mutating func skip(_ wire: WireType) {
        switch wire {
        case .varint: _ = readVarint()
        case .fixed64: _ = readFixed64()
        case .lengthDelimited: _ = readBytes()
        case .fixed32: _ = readFixed32()
        case .startGroup, .endGroup:
            // Groups are not used by Tieba's messages; abandon the rest of the buffer.
            pos = bytes.count
        }
    }
}
