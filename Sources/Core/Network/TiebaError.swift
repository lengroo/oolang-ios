import Foundation

/// A protocol error the server reported in a response's error field.
struct TiebaServerError: LocalizedError {
    let code: Int32
    let message: String

    var errorDescription: String? {
        message.isEmpty ? "贴吧返回了错误 \(code)" : message
    }
}

/// What went wrong before the server answered.
enum TiebaClientError: LocalizedError {
    case notLoggedIn
    case badStatus(Int)
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .notLoggedIn: return "先登录再操作"
        case .badStatus(let code): return "服务器返回 HTTP \(code)"
        case .unreadable(let why): return "看不懂服务器的回应：\(why)"
        }
    }
}

enum TiebaErrorReader {
    /// Reads field 1 of a protobuf response as tieba.Error and throws when its code is not zero,
    /// which is what ProtobufConverterFactory does for every response.
    static func check(_ bytes: [UInt8]) throws {
        var reader = ProtoReader(bytes)
        while let tag = reader.nextTag() {
            if tag.field == 1, tag.wire == .lengthDelimited {
                let body = reader.readBytes()
                if let error = parse(body), error.code != 0 {
                    throw error
                }
            } else {
                reader.skip(tag.wire)
            }
        }
    }

    private static func parse(_ bytes: [UInt8]) -> TiebaServerError? {
        var reader = ProtoReader(bytes)
        var code: Int32 = 0
        var message = ""
        while let tag = reader.nextTag() {
            switch tag.field {
            case 1 where tag.wire == .varint: code = reader.readInt32()
            case 2 where tag.wire == .lengthDelimited: message = reader.readString()
            default: reader.skip(tag.wire)
            }
        }
        return TiebaServerError(code: code, message: message)
    }

    /// Checks a form stack's JSON response the way checkJsonResponse does: a non-zero
    /// error_code throws, and a refreshed anti_stat.tbs is kept.
    static func checkJson(_ data: Data) throws {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TiebaClientError.unreadable("不是 JSON")
        }
        if let antiStat = object["anti_stat"] as? [String: Any],
           let tbs = antiStat["tbs"] as? String, !tbs.isEmpty {
            SessionStore.shared.updateTbs(tbs)
        }
        let code = numberOf(object["error_code"])
        if code != 0 {
            let message = (object["error_msg"] as? String) ?? ""
            throw TiebaServerError(code: Int32(code), message: message)
        }
    }

    private static func numberOf(_ value: Any?) -> Int {
        switch value {
        case let string as String: return Int(string) ?? 0
        case let number as NSNumber: return number.intValue
        case let double as Double: return Int(double)
        default: return 0
        }
    }
}
