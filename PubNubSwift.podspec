Pod::Spec.new do |s|
  s.name     = 'PubNubSwift'
  s.version  = '11.3.0'
  s.homepage = 'https://github.com/pubnub/swift'
  s.documentation_url = 'https://www.pubnub.com/docs/swift-native/pubnub-swift-sdk'
  s.authors = { 'PubNub, Inc.' => 'support@pubnub.com' }
  s.social_media_url = 'https://twitter.com/pubnub'
  s.license = { :type => 'PubNub Software Development Kit License', :file => 'LICENSE' }
  s.source = { :git => 'https://github.com/pubnub/swift.git', :tag => s.version }
  s.summary = 'PubNub Swift-based SDK for iOS, macOS, tvOS, watchOS & visionOS'
  s.description = <<-DESC

The PubNub Real-Time Network. Build real-time apps quickly and scale them globally.

                  DESC

  s.ios.deployment_target = '13.0'
  s.osx.deployment_target = '10.15'
  s.tvos.deployment_target = '13.0'
  s.watchos.deployment_target = '6.0'

  s.swift_version = '5.9'

  s.module_name = 'PubNubSDK'
  # Core SDK only: the Server SDK (Sources/PubNubServer) is not distributed through CocoaPods.
  s.source_files = 'Sources/PubNub/**/*.swift'
  # The Core SDK uses `package` access, which needs a Swift package name to compile.
  s.pod_target_xcconfig = { 'SWIFT_PACKAGE_NAME' => 'PubNubSDK' }
  
  s.resource_bundles = { "PubNubSwift" => ["Sources/PubNub/PrivacyInfo.xcprivacy"]}

  if defined?($PubNubAsStaticFramework)
    Pod::UI.puts "#{s.name}: Using overridden static_framework value of '#{$PubNubAsStaticFramework}'"
    s.static_framework = $PubNubAsStaticFramework
  else
    s.static_framework = false
  end
end
