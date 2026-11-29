import Foundation

/// Writes protobuf wire format. Only the fields a request sets are written, which is what the
/// 22.10 client does too.
struct ProtoWriter {
    private(set) var data: [UInt8] = []

    init() {}

    mutating func writeVarint(_ value: UInt64) {
        var remaining = value
        repeat {
            var byte = UInt8(remaining & 0x7F)
            remaining >>= 7
            if remaining != 0 { byte |= 0x80 }
            data.append(byte)
        } while remaining != 0
    }

    private mutating func writeTag(_ field: Int, _ wire: UInt64) {
        writeVarint(UInt64(field) << 3 | wire)
    }

    mutating func int32(_ field: Int, _ value: Int32) {
        writeTag(field, 0)
        writeVarint(UInt64(bitPattern: Int64(value)))
    }

    mutating func uint32(_ field: Int, _ value: UInt32) {
        writeTag(field, 0)
        writeVarint(UInt64(value))
    }

    mutating func int64(_ field: Int, _ value: Int64) {
        writeTag(field, 0)
        writeVarint(UInt64(bitPattern: value))
    }

    mutating func uint64(_ field: Int, _ value: UInt64) {
        writeTag(field, 0)
        writeVarint(value)
    }

    mutating func bool(_ field: Int, _ value: Bool) {
        writeTag(field, 0)
        writeVarint(value ? 1 : 0)
    }

    mutating func double(_ field: Int, _ value: Double) {
        writeTag(field, 1)
        var bits = value.bitPattern
        for _ in 0..<8 {
            data.append(UInt8(bits & 0xFF))
            bits >>= 8
        }
    }

    mutating func string(_ field: Int, _ value: String) {
        bytes(field, Array(value.utf8))
    }

    mutating func bytes(_ field: Int, _ value: [UInt8]) {
        writeTag(field, 2)
        writeVarint(UInt64(value.count))
        data.append(contentsOf: value)
    }

    mutating func message(_ field: Int, _ body: [UInt8]) {
        bytes(field, body)
    }
}
