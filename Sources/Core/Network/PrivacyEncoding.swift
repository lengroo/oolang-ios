import Foundation
import CryptoKit

/// The encoding device fields are sent in when requests say need_decrypt=1: the bytes are mixed
/// with a fixed key a 32-bit little-endian word at a time, then written six bits per character
/// from a shuffled alphabet, three bytes to four characters, and closed with a letter saying how
/// many bytes the last group held ('A' for a full group). Ported from PrivacyEncoding.kt.
enum PrivacyEncoding {
    private static let alphabet = Array("qogjOuCRNkfil5p4SQ3LAmxGKZTdesvB6z_YPahMI9t80rJyHW1DEwFbc7nUVX2-")
    private static let key: UInt32 = 0x2d382324

    static func encode(_ value: String) -> String {
        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "" }
        let data = Array(value.utf8)
        let length = data.count
        var words = [UInt32](repeating: 0, count: (length + 3) / 4)
        for i in 0..<length {
            words[i / 4] |= UInt32(data[i]) << (8 * UInt32(i % 4))
        }
        for i in 0..<(length / 4) {
            words[i] = key ^ rotateRight(words[i], 3)
        }
        if length % 4 != 0 {
            words[length / 4] ^= key
        }
        func byte(_ i: Int) -> UInt32 {
            if i < length {
                return (words[i / 4] >> (8 * UInt32(i % 4))) & 0xFF
            }
            return 0
        }
        var out = ""
        var i = 0
        while i < length {
            let b0 = byte(i)
            let b1 = byte(i + 1)
            let b2 = byte(i + 2)
            out.append(alphabet[Int(b0 & 0x3F)])
            out.append(alphabet[Int(b1 & 0x3F)])
            out.append(alphabet[Int(b2 & 0x3F)])
            let last = ((b1 >> 6) << 2) | ((b0 >> 6) << 4) | (b2 >> 6)
            out.append(alphabet[Int(last)])
            i += 3
        }
        out.append(Character(UnicodeScalar(65 + UInt32(length % 3))!))
        return out
    }

    private static func rotateRight(_ value: UInt32, _ n: UInt32) -> UInt32 {
        (value >> n) | (value << (32 - n))
    }
}

/// Signatures of form requests, from FormSignature.kt. Both cover every parameter, sorted by
/// name, as name=value pairs of raw values.
enum FormSignature {
    private static let signSecret = "tiebaclient!!!"
    private static let sigPrefix = "xYQnTnvXWuWqZxyc"

    /// sign: upper-case MD5 of the sorted parameters followed by the secret.
    static func sign(_ params: [(String, String)]) -> String {
        md5(signString(params)).uppercased()
    }

    /// sig: lower-case MD5 of the same string, with a fixed prefix.
    static func sig(_ params: [(String, String)]) -> String {
        md5(sigPrefix + signString(params))
    }

    private static func signString(_ params: [(String, String)]) -> String {
        params.sorted { $0.0 < $1.0 }.map { "\($0.0)=\($0.1)" }.joined() + signSecret
    }

    static func md5(_ text: String) -> String {
        Insecure.MD5.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// The parameters with sign, and sig when asked, all sorted by name.
    static func signedParams(_ params: [(String, String)], withSig: Bool) -> [(String, String)] {
        var all = params
        all.append(("sign", sign(params)))
        if withSig { all.append(("sig", sig(params))) }
        return all.sorted { $0.0 < $1.0 }
    }
}
