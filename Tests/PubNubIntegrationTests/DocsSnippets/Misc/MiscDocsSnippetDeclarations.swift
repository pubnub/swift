//
//  MiscDocsSnippetDeclarations.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// snippet.import
import PubNubSDK
import Foundation

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

// snippet.encrypt-data
func encryptDataExample() throws {
  // Initialize the crypto module with a cipher key
  let cryptoModule = CryptoModule.aesCbcCryptoModule(with: "Be7HHAmdGinTHPulC0aLIUHx7Bna10y2")
  // The message to encrypt
  let messageToEncrypt = Data("this is message".utf8)
  // Encrypt the message
  let encryptedMessage: Data = try cryptoModule.encrypt(data: messageToEncrypt).get()
  // Proceed with encrypted message
}
// snippet.end
// lint: used-by test_EncryptData_SampleFunction_RoundTripsMessage

// snippet.decrypt-data
func decryptDataExample() throws {
  // Initialize the crypto module with a cipher key
  let cryptoModule = CryptoModule.aesCbcCryptoModule(with: "Be7HHAmdGinTHPulC0aLIUHx7Bna10y2")
  // Encrypt a message to demonstrate its decryption later
  let messageToEncrypt = Data("this is message".utf8)
  let encryptedMessage = try cryptoModule.encrypt(data: messageToEncrypt).get()
  // Decrypt data
  let decryptedData: Data = try cryptoModule.decrypt(data: encryptedMessage).get()
  // Proceed with decrypted data
}
// snippet.end
// lint: used-by test_DecryptData_SampleFunction_RoundTripsMessage
