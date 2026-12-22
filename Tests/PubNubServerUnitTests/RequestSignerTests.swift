//
//  RequestSignerTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
import PubNubSDK
@testable import PubNubServerSDK

final class RequestSignerTests: XCTestCase {
  private let javaScriptSigner = RequestSigner(publishKey: "myPublishKey", secretKey: "mySecretKey")
  private let testSigner = RequestSigner(publishKey: "pub-c-key", secretKey: "sec-c-test-only-not-a-real-key")

  func test_Signed_AuditChannelRequest_MatchesJavaScriptVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/auth/audit/sub-key/mySubscribeKey?channel=ch1&uuid=myUUID&pnsdk=PubNub-JS-Nodejs/suchJavascript"
    )

    let signed = try javaScriptSigner.signed(request, timestamp: 1_317_427_200)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.I7AFqanrAAtwVfvLHyKECTWw7UcZmwbRnwENpXdGB9E")
  }

  func test_Signed_AuditChannelGroupRequest_MatchesJavaScriptVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/auth/audit/sub-key/mySubscribeKey?" +
      "channel-group=cg1&uuid=myUUID&pnsdk=PubNub-JS-Nodejs/suchJavascript"
    )

    let signed = try javaScriptSigner.signed(request, timestamp: 1_317_427_200)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.2hdDeYpF_Hoo4XLK2CMlZApcLin5lJxh6vsKMQnTet8")
  }

  func test_Signed_AuditAuthKeysRequest_MatchesJavaScriptVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/auth/audit/sub-key/mySubscribeKey?auth=key1,key2&uuid=myUUID&pnsdk=PubNub-JS-Nodejs/suchJavascript"
    )

    let signed = try javaScriptSigner.signed(request, timestamp: 1_317_427_200)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.lVKZELiJFleDoPqMkSgojCUsX39AZqop7bKVyHv-T_s")
  }

  func test_Signed_GrantChannelsRequest_MatchesJavaScriptVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/auth/grant/sub-key/mySubscribeKey?" +
      "channel=ch1,ch2&auth=key1,key2&r=0&w=0&m=0&d=0&g=0&j=0&u=0&uuid=myUUID&pnsdk=PubNub-JS-Nodejs/suchJavascript"
    )

    let signed = try javaScriptSigner.signed(request, timestamp: 1_317_427_200)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.LEJCwKOBTApWy5jcdXPmtN1_N2aaJx0ZN3krPY6oLu8")
  }

  func test_Signed_GrantChannelGroupsRequest_MatchesJavaScriptVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/auth/grant/sub-key/mySubscribeKey?" +
      "channel-group=cg1,cg2&auth=key1,key2&r=1&w=1&m=0&d=0&g=0&j=0&u=0&uuid=myUUID&pnsdk=PubNub-JS-Nodejs/suchJavascript"
    )

    let signed = try javaScriptSigner.signed(request, timestamp: 1_317_427_200)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.ju-0ZJpcAk_Qm1vXe5FVsj6pkamMNkd6oatZAW_bLQ0")
  }

  func test_Signed_GrantChannelGroupsWithTTLRequest_MatchesJavaScriptVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/auth/grant/sub-key/mySubscribeKey?" +
      "channel-group=cg1,cg2&auth=key1,key2&r=1&w=1&m=0&d=0&ttl=1337&g=0&j=0&u=0&uuid=myUUID&" +
      "pnsdk=PubNub-JS-Nodejs/suchJavascript"
    )

    let signed = try javaScriptSigner.signed(request, timestamp: 1_317_427_200)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.zneRpaqzdxJPegBrJHWMzj-mD8QVBxqh8Zl15N7n2d4")
  }

  func test_Signed_GrantUserIdsRequest_MatchesJavaScriptVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/auth/grant/sub-key/mySubscribeKey?" +
      "target-uuid=uuid-1,uuid-2&auth=key1,key2&r=0&w=0&m=0&d=1&g=1&j=0&u=1&uuid=myUUID&pnsdk=PubNub-JS-Nodejs/suchJavascript"
    )

    let signed = try javaScriptSigner.signed(request, timestamp: 1_317_427_200)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.v2PTWPil0EaEYHemsVjZFKXeW4n26ZaEND9bfQYoi8M")
  }

  func test_Signed_AnyRequest_AddsTimestampQueryItem() throws {
    let request = try makeRequest("https://ps.pndsn.com/v2/auth/audit/sub-key/mySubscribeKey?uuid=myUUID")

    let signed = try javaScriptSigner.signed(request, timestamp: 1_317_427_200)

    XCTAssertEqual(queryValue("timestamp", in: signed), "1317427200")
  }

  func test_Signed_GetPublish_MatchesJavaScriptHMACVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/publish/pub-c-key/sub-c-key/0/channel/0/%22hello%22?" +
      "auth=token&pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user"
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.cxzq32o2yAJzeMaA2MrcvFGPWlP4iG_ZcssBajXHUCw")
  }

  func test_Signed_GetPublishWithUnicodeSecretKey_MatchesJavaScriptHMACVector() throws {
    let signer = RequestSigner(publishKey: "pub-c-key", secretKey: "sëcret-🔐")
    let request = try makeRequest(
      "https://ps.pndsn.com/publish/pub-c-key/sub-c-key/0/channel/0/%22hello%22?" +
      "auth=token&pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user"
    )

    let signed = try signer.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.1HwVhygl_KfT8Ig3ilZ6Qa-XwhFjpub3Wo8_o9lDiNw")
  }

  func test_Signed_PostGrantWithUnicodeBody_MatchesJavaScriptHMACVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v3/pam/sub-c-key/grant?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "POST",
      body: #"{"ttl":15,"permissions":{"resources":{"channels":{"ch-ünïcode":1}}}}"#
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.7m6PHUunm_tDSRWfn76eFjOxp0L61zSBRFmOKlvKxUE")
  }

  func test_Signed_PostGrantWithUnicodeSecretKey_MatchesJavaScriptHMACVector() throws {
    let signer = RequestSigner(publishKey: "pub-c-key", secretKey: "sëcret-🔐")
    let request = try makeRequest(
      "https://ps.pndsn.com/v3/pam/sub-c-key/grant?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "POST",
      body: #"{"ttl":15,"permissions":{"resources":{"channels":{"ch-ünïcode":1}}}}"#
    )

    let signed = try signer.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.K8nI806bFIMJNGIrAin6V5xugAb3wDVeFJ4vGJUDWnk")
  }

  func test_Signed_PatchWithBody_IncludesBody() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/objects/sub-c-key/uuids/user?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "PATCH",
      body: #"{"name":"x"}"#
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.sjQEMz7DLXX-I7VO-97pgTF9P8Y1PYf42P0q8Qyl-oM")
  }

  func test_Signed_PutDataSyncReplaceWithBody_MatchesJavaScriptHMACVector() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v1/datasync/subkeys/sub-c-key/users/user-1?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "PUT",
      body: #"{"classVersion":1,"payload":{"name":"x"}}"#
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.5IJNuu9zc3jiTY3xoOtysQ5mokJeaCvJ-jZYPryOXOA")
  }

  func test_Signed_DeleteWithBody_ExcludesBody() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v3/pam/sub-c-key/grant/token-abc?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "DELETE",
      body: "ignored"
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.sZ6ScCuYHFJp_iVaZnjufEogLVdGBytISb9hKUnfADs")
  }

  func test_Signed_PostWithByteOrderMarkBody_SignsBodyBytesUnchanged() throws {
    var request = try makeRequest(
      "https://ps.pndsn.com/v3/pam/sub-c-key/grant?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "POST"
    )
    request.httpBody = Data([0xEF, 0xBB, 0xBF]) + Data(#"{"ttl":15}"#.utf8)

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.rIjd3RTXSg35VqMkIFJatfV-U63cMBO0af48d0dKNws")
  }

  func test_Signed_PostWithNonUTF8Body_ThrowsRequestMutatorFailure() throws {
    var request = try makeRequest(
      "https://ps.pndsn.com/v3/pam/sub-c-key/grant?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "POST"
    )
    request.httpBody = Data([0x7B, 0xFF, 0x7D])

    XCTAssertThrowsError(try testSigner.signed(request, timestamp: 1_700_000_000)) { error in
      XCTAssertEqual(error.pubNubError?.reason, .requestMutatorFailure)
    }
  }

  func test_Signed_PostPublishWithNonUTF8Body_IsSignedAsGetWithoutBody() throws {
    var request = try makeRequest(
      "https://ps.pndsn.com/publish/pub-c-key/sub-c-key/0/channel/0?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "POST"
    )
    request.httpBody = Data([0x1F, 0x8B, 0x08, 0x00, 0xFF])

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.SAlIoXeOgV7dA55gTdtrnA2pEl9fhwxmR7HsZNIrVpo")
  }

  func test_Signed_PostPublish_IsSignedAsGetWithoutBody() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/publish/pub-c-key/sub-c-key/0/channel/0?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "POST",
      body: #""hello""#
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.SAlIoXeOgV7dA55gTdtrnA2pEl9fhwxmR7HsZNIrVpo")
  }

  func test_Signed_PostPublishWithDifferentBody_ProducesSameSignature() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/publish/pub-c-key/sub-c-key/0/channel/0?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user",
      method: "POST",
      body: #"{"text":"a different and much longer message"}"#
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.SAlIoXeOgV7dA55gTdtrnA2pEl9fhwxmR7HsZNIrVpo")
  }

  func test_Signed_GetPublishWithoutBody_MatchesPostPublishSignature() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/publish/pub-c-key/sub-c-key/0/channel/0?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user"
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.SAlIoXeOgV7dA55gTdtrnA2pEl9fhwxmR7HsZNIrVpo")
  }

  func test_Signed_CompressedPublishWithMetaAndEncodedChannel_IsSignedAsGetWithoutBody() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/publish/pub-c-key/sub-c-key/0/ch%20%C3%BC/0?meta=%7B%22k%22%3A%22v%22%7D&store=1&ttl=24&uuid=user",
      method: "POST",
      body: #"{"text":"compressed publish"}"#
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.9ogCTAelAdmE0iCcrOUW492KiSoOgIhxYwtcQv9uXYc")
  }

  func test_Signed_QueryValueWithReservedCharacters_EncodesThemCanonically() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/presence/sub-key/sub-c-key/channel/ch?filter=a%20b!~*'(),/&pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user"
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.o15dHuIfQJIT6PoKN6tsSwSSN2OejCisoXNGDr7tuUo")
  }

  func test_Signed_QueryValueWithNonASCIICharacters_EncodesThemAsUppercaseUTF8() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/presence/sub-key/sub-c-key/channel/ch?" +
      "channel=ch-%c3%bcn%c3%afcode&pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user"
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.8-PMca2DLErRBgcLTysUlmcTzOstdHO7xbT8Cdjbp2g")
  }

  func test_Signed_UnsortedQueryItems_SortsThemByKeyInByteOrder() throws {
    let request = try makeRequest(
      "https://ps.pndsn.com/v2/presence/sub-key/sub-c-key/channel/ch?uuid=user&channel-group=cg&alpha=1&Zeta=2&channel=ch"
    )

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(queryValue("signature", in: signed), "v2.cVgKgErJ7eD7-K32HcdRMUbs0ZTgKuSNwjSTtDeXCn8")
  }

  func test_Signed_TimeRequest_ReturnsRequestUnchanged() throws {
    let request = try makeRequest("https://ps.pndsn.com/time/0?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user")

    let signed = try testSigner.signed(request, timestamp: 1_700_000_000)

    XCTAssertEqual(signed.url?.absoluteString, "https://ps.pndsn.com/time/0?pnsdk=PubNub-JS-Nodejs/13.1.3&uuid=user")
  }

  func test_Mutate_AfterClockAdvances_SignsWithTimeOfMutation() throws {
    let mutationExpect = XCTestExpectation(description: "Mutation")
    var currentTime = Date(timeIntervalSince1970: 1_700_000_000)
    let signer = RequestSigner(publishKey: "pub-c-key", secretKey: "sec-c-test-only-not-a-real-key") { currentTime }
    let request = try makeRequest("https://ps.pndsn.com/v2/presence/sub-key/sub-c-key/channel/ch?uuid=user")
    currentTime = Date(timeIntervalSince1970: 1_700_000_005)

    signer.mutate(request, for: HTTPSession()) { result in
      switch result {
      case let .success(mutated):
        XCTAssertEqual(self.queryValue("timestamp", in: mutated), "1700000005")
        XCTAssertEqual(self.queryValue("signature", in: mutated), "v2.tle84jxp4zzHiLwuehXDUG2wry7NhnFU_3fUyLHe6pg")
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      mutationExpect.fulfill()
    }

    wait(for: [mutationExpect], timeout: 1.0)
  }

  func test_SignedAtTimeOfSigning_FileDownloadRequest_SignsEncodedPathAndQueryAsSent() throws {
    let signer = RequestSigner(publishKey: "pub-c-key", secretKey: "sec-c-test-only-not-a-real-key") {
      Date(timeIntervalSince1970: 1_700_000_000)
    }
    let request = try makeRequest(
      "https://ps.pndsn.com/v1/files/sub-c-key/channels/my%20channel/files/file-id/report%20final.txt?" +
      "pnsdk=PubNub-Swift/1.0&uuid=user"
    )

    let signed = try signer.signed(request)

    XCTAssertEqual(
      signed.url?.absoluteString,
      "https://ps.pndsn.com/v1/files/sub-c-key/channels/my%20channel/files/file-id/report%20final.txt?" +
      "pnsdk=PubNub-Swift/1.0&uuid=user&timestamp=1700000000&signature=v2.7an1O3ASGUoQ5CwIj9NqBiiuHyRU781TPpvOYJNS9A4"
    )
  }

  func test_Signature_KotlinHMACVector_IsPrefixedURLSafeBase64WithoutPadding() {
    let signer = RequestSigner(publishKey: "", secretKey: "key")

    let signature = signer.signature(for: "data")

    XCTAssertEqual(signature, "v2.UDH-PZicbRU3oBP6bnOdojRj_a7DtwE32Cjjas4iG9A")
  }
}

// MARK: - Helpers

private extension RequestSignerTests {
  func makeRequest(_ url: String, method: String = "GET", body: String? = nil) throws -> URLRequest {
    var request = URLRequest(url: try XCTUnwrap(URL(string: url)))
    request.httpMethod = method
    request.httpBody = body.map { Data($0.utf8) }
    return request
  }

  func queryValue(_ name: String, in request: URLRequest) -> String? {
    request.url
      .flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
      .queryItems?
      .first { $0.name == name }?
      .value
  }
}
