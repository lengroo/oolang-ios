import Foundation
import CryptoKit
import UIKit

/// Uploads a picture the way ImageUploader does: five-hundred-kilobyte chunks, the last one marked
/// as the finish, and the answer to that one carries the picture's id.
enum ImageUploader {
    private static let chunkSize = 512_000

    /// Uploads one picture and returns the token that embeds it in a post.
    ///
    /// @param original keeps the picture as it is instead of shrinking it first
    static func upload(
        image: UIImage,
        forumName: String,
        original: Bool = false
    ) async throws -> String {
        let prepared = original ? image : shrink(image)
        guard let bytes = prepared.jpegData(compressionQuality: original ? 1.0 : 0.86) else {
            throw TiebaClientError.unreadable("图片读取失败")
        }

        let size = bytes.count
        let digest = Insecure.MD5.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let resourceId = digest + String(chunkSize)
        let total = (size + chunkSize - 1) / chunkSize
        // UIImage.size is in points; the server wants pixels, so the screen scale is applied.
        let width = Int(prepared.size.width * prepared.scale)
        let height = Int(prepared.size.height * prepared.scale)

        var lastPicId = ""
        for index in 0..<total {
            let start = index * chunkSize
            let end = min(start + chunkSize, size)
            let chunk = [UInt8](bytes[start..<end])
            let isFinish = index == total - 1
            let result = try await OolongAPI.shared.uploadPictureChunk(
                resourceId: resourceId,
                chunkNo: index + 1,
                isFinish: isFinish,
                size: size,
                width: width,
                height: height,
                saveOrigin: original,
                watermark: SettingsStore.shared.picWatermarkType,
                forumName: forumName,
                bytes: chunk
            )
            if isFinish {
                lastPicId = result.picId
                if lastPicId.isEmpty {
                    throw TiebaClientError.unreadable("服务器没有返回图片编号")
                }
                // #(pic,id,width,height) is how the app embeds a picture in a post's text.
                let w = result.width > 0 ? result.width : width
                let h = result.height > 0 ? result.height : height
                return "#(pic,\(lastPicId),\(w),\(h))"
            }
        }
        throw TiebaClientError.unreadable("图片没有上传完整")
    }

    /// Keeps a picture under a megapixel and a half, which is what a post needs.
    private static func shrink(_ image: UIImage) -> UIImage {
        let limit: CGFloat = 1600
        let longest = max(image.size.width, image.size.height)
        guard longest > limit else { return image }
        let scale = limit / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
