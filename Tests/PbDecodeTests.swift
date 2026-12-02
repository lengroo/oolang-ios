import XCTest
@testable import Oolong

/// The hand-written protobuf layer: what the writer builds, the reader must read back —
/// a forum page with one thread, and the captcha fields of a reply refusal.
final class PbDecodeTests: XCTestCase {
    func testForumPageDecodesOneThread() {
        var thread = ProtoWriter()
        thread.int64(1, 12345)
        thread.string(3, "测试标题")
        thread.int32(4, 7)
        thread.int32(9, 1)
        var data = ProtoWriter()
        data.message(7, thread.data)
        var outer = ProtoWriter()
        outer.message(2, data.data)

        let page = PbDecode.forumPage(outer.data)
        XCTAssertEqual(page.threads.count, 1)
        XCTAssertEqual(page.threads[0].id, 12345)
        XCTAssertEqual(page.threads[0].title, "测试标题")
        XCTAssertEqual(page.threads[0].replyNum, 7)
        XCTAssertTrue(page.threads[0].isTop)
    }

    func testCaptchaChallengeParsesPostAntiInfo() {
        var info = ProtoWriter()
        info.string(3, "1")
        info.string(4, "md5-abc")
        info.string(6, "6")
        info.string(12, "https://example.com/captcha")
        var body = ProtoWriter()
        body.message(14, info.data)

        let challenge = CaptchaChallenge.parse(data: body.data)
        XCTAssertNotNil(challenge)
        XCTAssertEqual(challenge?.vcodeMd5, "md5-abc")
        XCTAssertEqual(challenge?.vcodeType, "6")
        XCTAssertEqual(challenge?.picUrl, "https://example.com/captcha")
        XCTAssertEqual(challenge?.needVcode, true)
        XCTAssertTrue(challenge?.inApp == true)
    }

    func testCaptchaChallengeNeedsAPage() {
        var info = ProtoWriter()
        info.string(4, "md5-only")
        var body = ProtoWriter()
        body.message(14, info.data)
        XCTAssertNil(CaptchaChallenge.parse(data: body.data))
    }

    func testKwEncoderEncodesSpacesAsPlus() {
        XCTAssertEqual(KwEncoder.encode("a b"), "a+b")
        XCTAssertEqual(KwEncoder.encode("a+b"), "a%2Bb")
        XCTAssertTrue(KwEncoder.encode("吧").hasPrefix("%"))
    }
}
