//
//  IntegrationTestCredentials.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// The keyset for the standard integration suites, read from `SDK_PUB_KEY` and `SDK_SUB_KEY`
struct IntegrationTestCredentials {
  let publishKey: String
  let subscribeKey: String

  init(environment: [String: String] = ProcessInfo.processInfo.environment) throws {
    publishKey = try requiredEnvironmentValue(for: "SDK_PUB_KEY", in: environment)
    subscribeKey = try requiredEnvironmentValue(for: "SDK_SUB_KEY", in: environment)
  }
}

/// The keyset for the DataSync integration suites, read from `SDK_DS_PUB_KEY`, `SDK_DS_SUB_KEY`, and `SDK_DS_SECRET_KEY`, with an optional `SDK_DS_ORIGIN` override
struct DataSyncTestCredentials {
  let publishKey: String
  let subscribeKey: String
  let secretKey: String
  let origin: String

  init(environment: [String: String] = ProcessInfo.processInfo.environment) throws {
    publishKey = try requiredEnvironmentValue(for: "SDK_DS_PUB_KEY", in: environment)
    subscribeKey = try requiredEnvironmentValue(for: "SDK_DS_SUB_KEY", in: environment)
    secretKey = try requiredEnvironmentValue(for: "SDK_DS_SECRET_KEY", in: environment)
    origin = environmentValue(for: "SDK_DS_ORIGIN", in: environment) ?? "ps.pndsn.com"
  }
}

/// Thrown when a credential variable is missing from the test process environment
struct MissingCredentialError: Error, CustomStringConvertible {
  let name: String

  var description: String {
    "\(name) is not set. Pass it to xcodebuild as TEST_RUNNER_\(name)."
  }
}

/// The configuration for the standard integration suites
func integrationConfiguration(userId: String = "test-uuid") throws -> PubNubConfiguration {
  let credentials = try IntegrationTestCredentials()

  return PubNubConfiguration(
    publishKey: credentials.publishKey,
    subscribeKey: credentials.subscribeKey,
    userId: userId
  )
}

private func requiredEnvironmentValue(for name: String, in environment: [String: String]) throws -> String {
  guard let value = environmentValue(for: name, in: environment) else {
    throw MissingCredentialError(name: name)
  }

  return value
}

private func environmentValue(for name: String, in environment: [String: String]) -> String? {
  guard let value = environment[name], !value.isEmpty else {
    return nil
  }

  return value
}
