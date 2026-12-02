import XCTest
@testable import Oolong

/// The form stack's error check: a captcha demand throws CaptchaRequired with the
/// verification fields, a plain refusal throws TiebaServerError, success passes.
/// The test JSONs carry no anti_stat.tbs, so the check never touches the session store.
final class CheckJsonTests: XCTestCase {
    private func data(_ json: String) -> Data { Data(json.utf8) }

    func testErrorCode5ThrowsCaptchaWithInfoFields() throws {
        let json = """
        {"error_code": "5", "error_msg": "need vcode",
         "info": {"vcode_md5": "md5-1", "vcode_type": "6",
                  "vcode_pic_url": "https://example.com/captcha"}}
        """
        do {
            try TiebaErrorReader.checkJson(data(json))
            XCTFail("expected CaptchaRequired")
        } catch let error as CaptchaRequired {
            XCTAssertEqual(error.challenge.vcodeMd5, "md5-1")
            XCTAssertEqual(error.challenge.vcodeType, "6")
            XCTAssertEqual(error.challenge.picUrl, "https://example.com/captcha")
            XCTAssertEqual(error.localizedDescription, "需要完成验证才能发送")
        }
    }

    func testErrorCode6ThrowsCaptcha() {
        let json = """
        {"error_code": 6,
         "info": {"vcode_md5": "md5-2", "vcode_type": "6",
                  "vcode_pic_url": "https://example.com/captcha2"}}
        """
        XCTAssertThrowsError(try TiebaErrorReader.checkJson(data(json))) { error in
            XCTAssertTrue(error is CaptchaRequired)
        }
    }

    func testNeedVcodeWithZeroCodeThrowsCaptcha() throws {
        let json = """
        {"error_code": 0,
         "info": {"need_vcode": "1", "vcode_md5": "md5-3", "vcode_type": "6",
                  "vcode_pic_url": "https://example.com/captcha3"}}
        """
        do {
            try TiebaErrorReader.checkJson(data(json))
            XCTFail("expected CaptchaRequired")
        } catch let error as CaptchaRequired {
            XCTAssertTrue(error.challenge.needVcode)
            XCTAssertEqual(error.challenge.vcodeMd5, "md5-3")
        }
    }

    func testCaptchaFieldsAreReadFromAntiStatWhenInfoHasNone() throws {
        let json = """
        {"error_code": "5",
         "anti_stat": {"vcode_md5": "md5-anti", "vcode_type": "6",
                       "vcode_pic_url": "https://example.com/captcha-anti"}}
        """
        do {
            try TiebaErrorReader.checkJson(data(json))
            XCTFail("expected CaptchaRequired")
        } catch let error as CaptchaRequired {
            XCTAssertEqual(error.challenge.vcodeMd5, "md5-anti")
        }
    }

    func testCaptchaWithoutAPageFallsBackToThePlainError() {
        // A captcha demand with no page to open has nothing to show: the caller sees
        // the server error with the verification message instead of a dead sheet.
        let json = """
        {"error_code": "5", "error_msg": "",
         "info": {"vcode_md5": "md5-4", "vcode_type": "6"}}
        """
        XCTAssertThrowsError(try TiebaErrorReader.checkJson(data(json))) { error in
            guard let serverError = error as? TiebaServerError else {
                return XCTFail("expected TiebaServerError, got \(error)")
            }
            XCTAssertEqual(serverError.code, 5)
            XCTAssertEqual(serverError.message, "需要完成验证才能发送")
        }
    }

    func testPlainErrorThrowsTiebaServerError() {
        let json = """
        {"error_code": "22001", "error_msg": "forbidden"}
        """
        XCTAssertThrowsError(try TiebaErrorReader.checkJson(data(json))) { error in
            guard let serverError = error as? TiebaServerError else {
                return XCTFail("expected TiebaServerError, got \(error)")
            }
            XCTAssertEqual(serverError.code, 22001)
            XCTAssertEqual(serverError.message, "forbidden")
        }
    }

    func testSuccessPasses() {
        XCTAssertNoThrow(try TiebaErrorReader.checkJson(data("{\"error_code\": 0}")))
    }

    func testNonJsonThrowsUnreadable() {
        XCTAssertThrowsError(try TiebaErrorReader.checkJson(data("not json"))) { error in
            XCTAssertTrue(error is TiebaClientError)
        }
    }

    func testProtobufErrorCode5ThrowsCaptcha() throws {
        // The reply path: error field 1 (code 5) plus data field 2 carrying PostAntiInfo.
        var info = ProtoWriter()
        info.string(3, "1")
        info.string(4, "md5-proto")
        info.string(6, "6")
        info.string(12, "https://example.com/captcha-proto")
        var data = ProtoWriter()
        data.message(14, info.data)
        var error = ProtoWriter()
        error.int32(1, 5)
        error.string(2, "need vcode")
        var outer = ProtoWriter()
        outer.message(1, error.data)
        outer.message(2, data.data)
        do {
            try TiebaErrorReader.check(outer.data)
            XCTFail("expected CaptchaRequired")
        } catch let error as CaptchaRequired {
            XCTAssertEqual(error.challenge.vcodeMd5, "md5-proto")
            XCTAssertEqual(error.challenge.picUrl, "https://example.com/captcha-proto")
            XCTAssertTrue(error.challenge.needVcode)
        }
    }
}
