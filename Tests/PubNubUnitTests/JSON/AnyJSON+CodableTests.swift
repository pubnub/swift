//
//  AnyJSON+CodableTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
@testable import PubNubSDK

class AnyJSONCodableTests: XCTestCase {
  struct NonCodable: Hashable {
    var value: String
  }

  struct CodableStruct: Codable, Hashable {
    var value: String
  }

  private func makeExampleData() -> (list: [Any], dict: [String: Any]) {
    var list: [Any] = [
      "String",
      true,
      Float(1.348),
      Int.min,
      Int8.min,
      Int16.min,
      Int32.min,
      Int64.min,
      UInt.max,
      UInt8.max,
      UInt16.max,
      UInt32.max,
      UInt64.max
    ]

    var dict: [String: Any] = [
      "String": "String",
      "Bool": true,
      "Float": Float(1.348),
      "Int": Int.min,
      "Int8": Int8.min,
      "Int16": Int16.min,
      "Int32": Int32.min,
      "Int64": Int64.min,
      "UInt": UInt.max,
      "UInt8": UInt8.max,
      "UInt16": UInt16.max,
      "UInt32": UInt32.max,
      "UInt64": UInt64.max
    ]

    list.append(dict)
    list.append(list)
    dict["Dictionary"] = dict
    dict["Array"] = list

    return (list, dict)
  }

  func test_EncodeDictionary_RoundTripsSuccessfully() throws {
    let (_, exampleDict) = makeExampleData()
    let json = AnyJSON(exampleDict)

    let anyJSONDecode = try json.decode(AnyJSON.self)
    XCTAssertEqual(json, anyJSONDecode)

    let data = try json.jsonDataResult.get()
    let jsonDecoder = try Constant.jsonDecoder.decode(AnyJSON.self, from: data)
    XCTAssertEqual(json, jsonDecoder)
  }

  func test_EncodeEmptyDictionary_RoundTripsSuccessfully() throws {
    let json = AnyJSON([String: Any]())

    let anyJSONDecode = try json.decode(AnyJSON.self)
    XCTAssertEqual(json, anyJSONDecode)

    let data = try json.jsonDataResult.get()
    let jsonDecoder = try Constant.jsonDecoder.decode(AnyJSON.self, from: data)
    XCTAssertEqual(json, jsonDecoder)
  }

  func test_CompareSingleString_ReturnsEqual() throws {
    let testMessage = "abcdefg HIJKLMNO 123456789 !@#$%^&*()"
    let jsonString = AnyJSON(testMessage)
    let jsonStringLiteral = AnyJSON("abcdefg HIJKLMNO 123456789 !@#$%^&*()")

    XCTAssertEqual(jsonString, jsonStringLiteral)

    let stringified = try jsonString.jsonStringifyResult.get()
    XCTAssertEqual(stringified, try jsonStringLiteral.jsonStringifyResult.get())
    XCTAssertEqual(jsonString.debugDescription, testMessage)
  }

  func test_EncodeSingleString_ProducesQuotedData() throws {
    let testValue = "abcdefg HIJKLMNO 123456789 !@#$%^&*()"
    let json = AnyJSON(testValue)
    let jsonFromLiteral = AnyJSON("abcdefg HIJKLMNO 123456789 !@#$%^&*()")

    let jsonLiteralData = try XCTUnwrap(jsonFromLiteral.jsonData)
    let jsonData = try XCTUnwrap(json.jsonData)

    XCTAssertEqual(jsonLiteralData, jsonData)

    let valueLiteral = try XCTUnwrap(String(bytes: jsonLiteralData, encoding: .utf8))
    let valueJson = try XCTUnwrap(String(bytes: jsonData, encoding: .utf8))

    XCTAssertEqual(valueLiteral, "\"\(testValue)\"")
    XCTAssertEqual(valueJson, "\"\(testValue)\"")
  }

  func test_EncodeSingleInt_ProducesNumericData() throws {
    let testValue = 11_123_123
    let json = AnyJSON(testValue)
    let jsonFromLiteral = AnyJSON(11_123_123)

    let jsonLiteralData = try XCTUnwrap(jsonFromLiteral.jsonData)
    let jsonData = try XCTUnwrap(json.jsonData)

    XCTAssertEqual(jsonLiteralData, jsonData)

    let valueStringLiteral = try XCTUnwrap(String(bytes: jsonLiteralData, encoding: .utf8))
    let valueStringJson = try XCTUnwrap(String(bytes: jsonData, encoding: .utf8))

    XCTAssertEqual(valueStringLiteral, valueStringJson)

    let valueLiteral = Int(valueStringLiteral)
    let valueJson = Int(valueStringJson)

    XCTAssertEqual(valueLiteral, testValue)
    XCTAssertEqual(valueJson, testValue)
  }

  func test_EncodeSingleDouble_ProducesNumericData() throws {
    let testValue = 11123.2302342
    let json = AnyJSON(testValue)
    let jsonFromLiteral = AnyJSON(11123.2302342)

    let jsonLiteralData = try XCTUnwrap(jsonFromLiteral.jsonData)
    let jsonData = try XCTUnwrap(json.jsonData)

    XCTAssertEqual(jsonLiteralData, jsonData)

    let valueStringLiteral = try XCTUnwrap(String(bytes: jsonLiteralData, encoding: .utf8))
    let valueStringJson = try XCTUnwrap(String(bytes: jsonData, encoding: .utf8))

    XCTAssertEqual(valueStringLiteral, valueStringJson)

    let valueLiteral = Double(valueStringLiteral)
    let valueJson = Double(valueStringJson)

    XCTAssertEqual(valueLiteral, testValue)
    XCTAssertEqual(valueJson, testValue)
  }

  func test_EncodeSingleBool_ProducesBoolData() throws {
    let testValue = true
    let json = AnyJSON(testValue)
    let jsonFromLiteral = AnyJSON(true)

    let jsonLiteralData = try XCTUnwrap(jsonFromLiteral.jsonData)
    let jsonData = try XCTUnwrap(json.jsonData)

    XCTAssertEqual(jsonLiteralData, jsonData)

    let valueStringLiteral = try XCTUnwrap(String(bytes: jsonLiteralData, encoding: .utf8))
    let valueStringJson = try XCTUnwrap(String(bytes: jsonData, encoding: .utf8))

    XCTAssertEqual(valueStringLiteral, valueStringJson)

    let valueLiteral = Bool(valueStringLiteral)
    let valueJson = Bool(valueStringJson)

    XCTAssertEqual(valueLiteral, testValue)
    XCTAssertEqual(valueJson, testValue)
  }

  func test_EncodeArray_RoundTripsSuccessfully() throws {
    let (exampleList, _) = makeExampleData()
    let json = AnyJSON(exampleList)

    let data = try Constant.jsonEncoder.encode(json)
    let anyJSONDecode = try Constant.jsonDecoder.decode(AnyJSON.self, from: data)
    XCTAssertEqual(json, anyJSONDecode)
  }

  func test_EncodeEmptyArray_RoundTripsSuccessfully() throws {
    let json = AnyJSON([Any]())

    let anyJSONDecode = try json.decode(AnyJSON.self)
    XCTAssertEqual(json, anyJSONDecode)

    let data = try json.jsonDataResult.get()
    let jsonDecoder = try Constant.jsonDecoder.decode(AnyJSON.self, from: data)
    XCTAssertEqual(json, jsonDecoder)
  }

  // MARK: - Failed Coding

  func test_EncodeNonCodableInArray_ThrowsEncodingError() {
    let nonCodable = NonCodable(value: "Test")
    let json = AnyJSON([nonCodable])

    XCTAssertThrowsError(
      try json.jsonDataResult.get(),
      "Should throw EncodingError"
    ) { error in
      guard let encodingError = error as? EncodingError else {
        return XCTFail("Error was not the correct type of EncodingError")
      }

      switch encodingError {
      case let .invalidValue(value, context):
        XCTAssertEqual(nonCodable, (value as? AnyJSONType)?.rawValue as? NonCodable)
        XCTAssertEqual(context.codingPath.count, 1)
        XCTAssertNil(context.underlyingError)
        XCTAssertEqual(
          context.debugDescription,
          "AnyJSON could not encode invalid root-level JSON object"
        )
      @unknown default:
        XCTFail("New errors types were added that need to be accounted for")
      }
    }
  }

  func test_EncodeNonCodableInDictionary_ThrowsEncodingError() {
    let codableKey = "NonCodable"
    let nonCodable = NonCodable(value: "Test")
    let json = AnyJSON([codableKey: nonCodable])

    XCTAssertThrowsError(
      try json.jsonDataResult.get(),
      "Should throw EncodingError"
    ) { error in
      guard let encodingError = error as? EncodingError else {
        return XCTFail("Error was not the correct type of EncodingError")
      }

      switch encodingError {
      case let .invalidValue(value, context):
        XCTAssertEqual(nonCodable, (value as? AnyJSONType)?.rawValue as? NonCodable)
        XCTAssertEqual(context.codingPath.count, 1)
        XCTAssertNil(context.underlyingError)
        XCTAssertEqual(
          context.debugDescription,
          "AnyJSON could not encode invalid root-level JSON object"
        )
      @unknown default:
        XCTFail("New errors types were added that need to be accounted for")
      }
    }
  }

  // MARK: - NSNumber

  func test_InitWithNSNumberZero_ReturnsInteger() {
    let result = AnyJSONType(rawValue: NSNumber(value: 0))

    XCTAssertEqual(result, .integer(NSNumber(value: 0)))
  }

  func test_InitWithNSNumberOne_ReturnsInteger() {
    let result = AnyJSONType(rawValue: NSNumber(value: 1))

    XCTAssertEqual(result, .integer(NSNumber(value: 1)))
  }

  func test_InitWithNSNumberTrue_ReturnsBoolean() {
    let result = AnyJSONType(rawValue: NSNumber(value: true))

    XCTAssertEqual(result, .boolean(true))
  }

  func test_InitWithNSNumberFalse_ReturnsBoolean() {
    let result = AnyJSONType(rawValue: NSNumber(value: false))

    XCTAssertEqual(result, .boolean(false))
  }

  func test_InitWithNSNumberDoubleOne_ReturnsDouble() {
    let result = AnyJSONType(rawValue: NSNumber(value: 1.0))

    XCTAssertEqual(result, .double(NSNumber(value: 1.0)))
  }

  func test_EncodeNSNumberZeroOneAndTrue_ProducesNumbersAndBoolean() throws {
    let encoder = JSONEncoder()
    let values: [Any] = [NSNumber(value: 0), NSNumber(value: 1), NSNumber(value: true)]

    let data = try encoder.encode(AnyJSON(values))

    XCTAssertEqual(String(bytes: data, encoding: .utf8), "[0,1,true]")
  }

  func test_EncodeDictionaryOfNSNumbers_ProducesNumbers() throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let payload: [String: Any] = [
      "quantity": NSNumber(value: 1),
      "retries": NSNumber(value: 0),
      "ratio": NSNumber(value: 1.0),
      "count": NSNumber(value: 5)
    ]

    let data = try encoder.encode(AnyJSON(payload))

    XCTAssertEqual(String(bytes: data, encoding: .utf8), #"{"count":5,"quantity":1,"ratio":1,"retries":0}"#)
  }

  func test_EncodeJSONSerializationOutput_PreservesNumbersAndBooleans() throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let input = Data(#"{"a":1,"b":0,"c":true,"d":false,"e":1.5}"#.utf8)
    let object = try JSONSerialization.jsonObject(with: input)

    let data = try encoder.encode(AnyJSON(object))

    XCTAssertEqual(String(bytes: data, encoding: .utf8), #"{"a":1,"b":0,"c":true,"d":false,"e":1.5}"#)
  }

  func test_InitWithNativeBool_ReturnsBoolean() {
    let result = AnyJSONType(rawValue: true)

    XCTAssertEqual(result, .boolean(true))
  }

  func test_InitWithNativeInt_ReturnsInteger() {
    let result = AnyJSONType(rawValue: 1)

    XCTAssertEqual(result, .integer(NSNumber(value: 1)))
  }

  func test_InitWithNativeDouble_ReturnsDouble() {
    let result = AnyJSONType(rawValue: 1.0)

    XCTAssertEqual(result, .double(NSNumber(value: 1.0)))
  }

  func test_EncodeNativeBoolIntAndDouble_ProducesBooleanAndNumbers() throws {
    let encoder = JSONEncoder()
    let values: [Any] = [true, false, 0, 1, 1.5]

    let data = try encoder.encode(AnyJSON(values))

    XCTAssertEqual(String(bytes: data, encoding: .utf8), "[true,false,0,1,1.5]")
  }

  // MARK: - AnyJSONCodingKey

  func test_AnyJSONTypeCodingKey_InitWithInt_ReturnsNilIntAndStringDescription() {
    let intValue = 1
    let keys = AnyJSONType.AnyJSONTypeCodingKey(intValue: intValue)

    XCTAssertNil(keys?.intValue)
    XCTAssertEqual(keys?.stringValue, intValue.description)
  }
}
