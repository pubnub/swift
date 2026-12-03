//
//  DataSyncConfiguration.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// The configuration authorizing the DataSync User, Channel, and Membership integration test suites
func dataSyncConfiguration() throws -> PubNubConfiguration {
  try dataSyncConfiguration(granting: .userChannelMembership)
}

/// The configuration authorizing the DataSync healthcare Entity and Relationship integration test suites
func dataSyncHealthcareConfiguration() throws -> PubNubConfiguration {
  try dataSyncConfiguration(granting: .healthcareAdmin)
}

/// The configuration reading the DataSync healthcare classes through the `__default__` projection
func dataSyncHealthcareDefaultProjectionConfiguration() throws -> PubNubConfiguration {
  try dataSyncConfiguration(granting: .healthcareDefault)
}

/// The configuration authorizing a subscribe to the DataSync healthcare projection channels
func dataSyncHealthcareSubscribeConfiguration() throws -> PubNubConfiguration {
  try dataSyncConfiguration(granting: .healthcareSubscribe)
}

/// The configuration authorizing a subscribe to the DataSync built-in object channels
func dataSyncSubscribeConfiguration() throws -> PubNubConfiguration {
  try dataSyncConfiguration(granting: .userChannelMembershipSubscribe)
}

/// A configuration carrying a freshly granted token for `grant`.
private func dataSyncConfiguration(granting grant: DataSyncGrant) throws -> PubNubConfiguration {
  let credentials = try DataSyncTestCredentials()
  let authToken = try DataSyncTokenGrant.token(
    origin: credentials.origin,
    secretKey: credentials.secretKey,
    subscribeKey: credentials.subscribeKey,
    publishKey: credentials.publishKey,
    grant: grant
  )
  return PubNubConfiguration(
    publishKey: credentials.publishKey,
    subscribeKey: credentials.subscribeKey,
    userId: randomString(),
    authToken: authToken,
    origin: credentials.origin
  )
}
