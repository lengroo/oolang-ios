import Foundation

/// A multipart form of text fields followed by one file part, with no Content-Length on the
/// parts — the same shape as MultipartFormBody.kt, byte for byte, boundary included.
struct MultipartBody {
    let fields: [(String, String)]
    let fileField: String
    let file: [UInt8]

    var contentType: String {
        "multipart/form-data; boundary=\(TiebaConstants.multipartBoundary)"
    }

    func encoded() -> Data {
        var data = Data()
        let boundary = TiebaConstants.multipartBoundary
        for (name, value) in fields {
            data.append("--\(boundary)\r\n".data(using: .utf8)!)
            data.append("Content-Disposition: form-data; name=\"\(name)\"\r\n".data(using: .utf8)!)
            data.append("\r\n".data(using: .utf8)!)
            data.append(Data(value.utf8))
            data.append("\r\n".data(using: .utf8)!)
        }
        data.append("--\(boundary)\r\n".data(using: .utf8)!)
        data.append("Content-Disposition: form-data; name=\"\(fileField)\"; filename=\"file\"\r\n".data(using: .utf8)!)
        data.append("\r\n".data(using: .utf8)!)
        data.append(contentsOf: file)
        data.append("\r\n".data(using: .utf8)!)
        data.append("--\(boundary)--\r\n".data(using: .utf8)!)
        return data
    }
}
