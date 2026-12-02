import XCTest
@testable import Oolong

/// The one-click sign-in answers: only signed == "1" counts, a whole-call refusal
/// arrives as a string and decodes to nothing, the limits gate the batch.
final class MultiSignTests: XCTestCase {
    func testOnlySignedOnesCount() {
        let json = """
        {"error_code": 0, "info": [
            {"forum_id": "11", "signed": "1"},
            {"forum_id": "22", "signed": "0"},
            {"forum_id": "33", "signed": "1"},
            {"forum_id": "44", "signed": "2"}
        ]}
        """
        let result = MultiSignResult(json: Data(json.utf8))
        XCTAssertEqual(result.signedForumIds, [11, 33])
        XCTAssertNil(result.refusal)
    }

    func testWholeCallRefusalDecodesToNothingWithReason() {
        let json = """
        {"error_code": 0, "info": "too fast",
         "error": {"usermsg": "操作太快了"}}
        """
        let result = MultiSignResult(json: Data(json.utf8))
        XCTAssertTrue(result.signedForumIds.isEmpty)
        XCTAssertEqual(result.refusal, "操作太快了")
    }

    func testSignResultReadsIsSignIn() {
        let signed = """
        {"user_info": {"is_sign_in": "1", "cont_sign_num": "5",
                       "user_sign_rank": "2", "sign_bonus_point": "10",
                       "level_name": "Lv3"}}
        """
        let yes = SignResult(json: Data(signed.utf8))
        XCTAssertTrue(yes.isSigned)
        XCTAssertEqual(yes.continuousDays, 5)
        XCTAssertEqual(yes.levelName, "Lv3")

        let notSigned = """
        {"user_info": {"is_sign_in": "0", "cont_sign_num": "0"}}
        """
        XCTAssertFalse(SignResult(json: Data(notSigned.utf8)).isSigned)
    }

    func testSignForumListReadsLimits() {
        let json = """
        {"level": "5", "msign_step_num": "10"}
        """
        let result = SignForumListResult(json: Data(json.utf8))
        XCTAssertEqual(result.minLevel, 5)
        XCTAssertEqual(result.stepNumber, 10)
    }
}
