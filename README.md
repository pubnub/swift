<img width="1920" height="600" alt="swift-header" src="https://github.com/user-attachments/assets/1cb177eb-a540-421e-b6dd-89d52e740c28" />

# PubNub Swift SDK

[![Platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fpubnub%2Fswift%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/pubnub/swift)
[![Swift Package Manager compatible](https://img.shields.io/badge/Swift%20Package%20Manager-compatible-brightgreen.svg)](https://github.com/apple/swift-package-manager)
[![Carthage Compatible](https://img.shields.io/badge/Carthage-compatible-4BC51D.svg?style=flat)](https://github.com/Carthage/Carthage)

PubNub provides global infrastructure for real-time, interactive applications.

Publish and receive messages in Swift. Use this SDK for iOS, macOS, tvOS, watchOS, and visionOS applications.

[Documentation](https://www.pubnub.com/docs/sdks/swift) · [API reference](https://www.pubnub.com/docs/sdks/swift/api-reference/publish-and-subscribe) · [Changelog](https://www.pubnub.com/docs/sdks/swift/changelog) · [Support](https://support.pubnub.com/)

## Requirements

| Requirement | Supported version or setup |
| --- | --- |
| Xcode | [Xcode 15.0 or later](https://www.pubnub.com/docs/sdks/swift) |
| Apple platforms | [iOS, macOS, tvOS, watchOS, and visionOS targets supported by the Swift SDK](https://www.pubnub.com/docs/sdks/swift/platform-support) |
| Swift Package Manager | Add `https://github.com/pubnub/swift.git`, select Up to Next Major Version from `11.0.0`, and link the `PubNubSDK` product to the application target. |

## Installation

In Xcode, choose File > Add Package Dependencies and add:

```text
https://github.com/pubnub/swift.git
```

Swift Package Manager is the recommended installation method.

### CocoaPods

Use this method only in existing CocoaPods projects. CocoaPods Trunk has been read-only since December 2, 2026, so new PubNubSwift versions are no longer published there. The last version on Trunk is 11.2.0. Install later versions from this repository by tag. Add the following to the application's Podfile, replacing `<version>` with a [release tag](https://github.com/pubnub/swift/tags):

```ruby
pod 'PubNubSwift', :git => 'https://github.com/pubnub/swift.git', :tag => '<version>'
```

A Podfile line such as `pod 'PubNubSwift', '~> 11.2'` resolves against Trunk and never installs a version later than 11.2.0. A Git source installs exactly the tag you set, so version ranges don't apply. To upgrade, change `:tag` to the new version and run `pod install`.

For other installation methods, see [environment setup](https://www.pubnub.com/docs/sdks/swift#setup).

## Quickstart

This example runs in an iOS Swift application. It subscribes to `hello_world`, publishes one message, and prints the received text.

### Get your keys

1. Open the [PubNub Admin Portal](https://admin.pubnub.com/).
2. Create an app and a keyset for development, or select an existing development keyset.
3. Copy its publish key and subscribe key.

If Access Manager is enabled, obtain a token from your trusted backend and call `pubnub.set(token: token)`. Keep the secret key on the backend.

### Send and receive a message

Place the following in an application-owned model or controller and call `start()` once during application startup:

Replace the key placeholders. Use a User ID that identifies the user or device in your app.

```swift
import Foundation
import PubNubSDK

final class PubNubHelloWorld {
  private let pubnub: PubNub
  private var subscription: Subscription?
  
  init() {
    let configuration = PubNubConfiguration(
      publishKey: "YOUR_PUBLISH_KEY",
      subscribeKey: "YOUR_SUBSCRIBE_KEY",
      userId: "hello-world-user"
    )
    
    pubnub = PubNub(configuration: configuration)
  }
  
  func start() {
    pubnub.onConnectionStateChange = { [weak self] status in
      guard status.isConnected else {
        return 
      }
      
      self?.pubnub.publish(
        channel: "hello_world",
        message: "Hello world"
      ) { result in
        if case let .failure(error) = result {
          print("Publish failed: \(error)")
        }
      }
    }
    
    subscription = pubnub
      .channel("hello_world")
      .subscription()
    
    subscription?.onMessage = { [weak self] message in
      print(message.payload.stringOptional ?? "")
      
      // Done with the example: release the connection listener and the subscription.
      self?.pubnub.onConnectionStateChange = nil
      self?.subscription?.unsubscribe()
    }
    
    subscription?.subscribe()
  }
}
```

### Run the example

```text
Run the application target from Xcode.
```

The Xcode console should show:

```text
Hello world
```

Keep a strong reference to the active subscription, and call `subscription.unsubscribe()` and clear `pubnub.onConnectionStateChange` when they are no longer needed.

For a complete application, see the [getting started guide](https://www.pubnub.com/docs/sdks/swift).

## Next steps

| Task | Documentation |
| --- | --- |
| Configure the client | [Configuration](https://www.pubnub.com/docs/sdks/swift/api-reference/configuration) |
| Work with subscriptions and messages | [Publish & Subscribe](https://www.pubnub.com/docs/sdks/swift/api-reference/publish-and-subscribe) |
| Check channel occupancy | [Presence](https://www.pubnub.com/docs/sdks/swift/api-reference/presence) |
| Read message history | [Message Persistence](https://www.pubnub.com/docs/sdks/swift/api-reference/storage-and-playback) |

## Server SDK

The optional `PubNubServerSDK` library runs Access Manager's administrative operations from Swift. A `PubNubServer` client holds the keyset's secret key, signs every request it sends, grants tokens, and revokes them.

Use it in a Swift backend, or in a trusted internal tool that only your own team installs. Never use it in an app you distribute to end users: anyone who extracts the secret key from the app gets full access to the keyset. Client apps link only `PubNubSDK` and get their tokens from your backend.

### Install the Server SDK

Add the same package, and link the `PubNubServerSDK` product to the target alongside `PubNubSDK`. Carthage builds a `PubNubServerSDK` framework too. The CocoaPods pod contains only `PubNubSDK`.

### Grant a token

Grant Token needs Access Manager enabled on the keyset. Read the secret key from the environment or a secrets store instead of writing it in code:

```swift
import Foundation
import PubNubSDK
import PubNubServerSDK

guard let secretKey = ProcessInfo.processInfo.environment["PUBNUB_SECRET_KEY"], !secretKey.isEmpty else {
  fatalError("Set PUBNUB_SECRET_KEY to the Secret Key of your keyset")
}

let server = PubNubServer(
  configuration: PubNubConfiguration(
    publishKey: "YOUR_PUBLISH_KEY",
    subscribeKey: "YOUR_SUBSCRIBE_KEY",
    userId: "my-backend"
  ),
  secretKey: secretKey
)

// Grants "hello-world-user" read and write access to "hello_world" for 15 minutes
server.grantToken(
  ttl: 15,
  authorizedUserId: "hello-world-user",
  resources: PubNubServer.TokenResources(channels: ["hello_world": [.read, .write]])
) { result in
  switch result {
  case let .success(token):
    print("Send this token to the client: \(token)")
  case let .failure(error):
    print("Grant Token failed: \(error)")
  }
}
```

The client sets the token with `pubnub.set(token: token)`.

### Revoke a token

To invalidate a token before its TTL expires, revoke it. This also needs token revoke enabled on the keyset:

```swift
server.revokeToken(token) { result in
  switch result {
  case .success:
    print("Token revoked")
  case let .failure(error):
    print("Revoke Token failed: \(error)")
  }
}
```

### Run other operations

Use `server.pubnub` for every other operation: it works like a `PubNub` client, and its requests are signed.

## Build with an AI coding assistant

The [PubNub MCP server](https://www.pubnub.com/docs/ai/pubnub-mcp-server) gives an AI coding assistant access to PubNub SDK documentation and PubNub APIs. Connect the assistant to the hosted server at `https://mcp.pubnub.com`, or run `npx @pubnub/mcp@latest` locally.

The [server repository](https://github.com/pubnub/pubnub-mcp-server) has setup steps for VS Code, Cursor, Claude Code, Claude Desktop, Codex, Gemini CLI, and OpenCode.

## Before production

Use [Access Manager](https://www.pubnub.com/docs/sdks/swift/api-reference/access-manager) to grant each client the permissions it needs. Keep the secret key on your backend. Never include it in a distributed client. To grant tokens from a Swift backend, use the [Server SDK](#server-sdk).

Create one PubNub client and reuse it for the lifetime of the user/session. Keep strong references to active subscriptions and call `subscription.unsubscribe()` when an individual subscription is no longer needed.

Live delivery through PubNub SDKs is at-most-once. A subscriber can miss messages while disconnected or if its buffer overflows. For longer-gap recovery, see [Message Persistence](https://www.pubnub.com/docs/sdks/swift/api-reference/storage-and-playback).

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Xcode reports `No such module 'PubNubSDK'` | Add the Swift package to the correct application target and link the `PubNubSDK` product. See the [Swift SDK setup](https://www.pubnub.com/docs/sdks/swift). |
| A publish succeeds but no message appears | Check the message handler, subscription readiness, keyset, and channel name. |
| Callbacks are duplicated after recreating a SwiftUI view | Keep PubNub and its subscriptions in an owning model/service instead of constructing them from a repeatedly evaluated SwiftUI `body`. See [Publish & Subscribe](https://www.pubnub.com/docs/sdks/swift/api-reference/publish-and-subscribe). |
| Revoke Token fails with "Token revocation is disabled" | Enable token revoke in the keyset's Access Manager settings in the [Admin Portal](https://admin.pubnub.com/). |
| Extra clients or duplicate messages during development | Do not create subscriptions from repeated SwiftUI view rendering. Own the PubNub client and subscriptions in a model/application object and unsubscribe during lifecycle cleanup. |

For setup help, see [troubleshooting](https://www.pubnub.com/docs/sdks/swift). Check [network status](https://status.pubnub.com/) for service incidents.

## Releases

Read the [changelog](https://www.pubnub.com/docs/sdks/swift/changelog) before upgrading.

For a major version change, review the migration material in the [Swift SDK repository](https://github.com/pubnub/swift/tree/master/Documentation) and the [Swift SDK changelog](https://www.pubnub.com/docs/sdks/swift/changelog).

## Support and contributions

For setup or account help, contact [PubNub Support](https://support.pubnub.com/).

For a reproducible SDK bug, use [GitHub Issues](https://github.com/pubnub/swift/issues). Include the SDK version, runtime, and a small reproduction with credentials removed.

Build the Swift package and affected Apple targets, run the repository test suite, and include tests for behavioral changes before opening a pull request.

## License

See the [PubNub Software Development Kit License](https://github.com/pubnub/swift/blob/master/LICENSE).
