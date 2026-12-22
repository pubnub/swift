//
//  URL+PubNub.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

// NOTE: Still currently in beta for macOS https://developer.apple.com/documentation/uniformtypeidentifiers/
#if canImport(UniformTypeIdentifiers)
  import UniformTypeIdentifiers
#endif

#if os(iOS) || os(watchOS) || os(tvOS)
  import MobileCoreServices
#elseif os(macOS)
  import CoreServices
#endif

public extension URL {
  /// Returns a copy of the URL with the given query items added to its query.
  ///
  /// An item whose name is already in the query replaces the existing value in place. The existing query
  /// keeps its percent-encoding, and new names and values encode `+` and `?` as `%2B` and `%3F`,
  /// so neither is read as a space or as the start of the query.
  ///
  /// - Parameter queryItems: The unencoded query items to add
  /// - Returns: The URL with the added query items, or `nil` if the URL can't be parsed into components
  func appendingQueryItems(_ queryItems: [URLQueryItem]) -> URL? {
    guard var urlComponents = URLComponents(string: absoluteString) else {
      return nil
    }

    // Read the existing items percent-encoded, because decoding and re-encoding them would turn `%2B` back into `+`
    var percentEncodedQueryItems = urlComponents.percentEncodedQueryItems ?? []
    for newItem in Self.percentEncodedQueryItems(queryItems) {
      // The URL can encode the same name differently, such as `a+b` and `a%2Bb`, so match the decoded names
      let newName = newItem.name.removingPercentEncoding
      if let index = percentEncodedQueryItems.firstIndex(where: { $0.name.removingPercentEncoding == newName }) {
        percentEncodedQueryItems[index] = newItem
      } else {
        percentEncodedQueryItems.append(newItem)
      }
    }
    urlComponents.percentEncodedQueryItems = percentEncodedQueryItems

    return urlComponents.url
  }

  /// Percent-encodes query items the way `HTTPRouter` encodes a request's query
  private static func percentEncodedQueryItems(_ queryItems: [URLQueryItem]) -> [URLQueryItem] {
    var encoder = URLComponents()
    encoder.queryItems = queryItems
    encoder.percentEncodedQuery = encoder.percentEncodedQuery?.additionalQueryEncoding

    return encoder.percentEncodedQueryItems ?? []
  }

  /// The size of the file found at the URL
  ///
  /// Will return a value of 0 if the file cannot be found
  var sizeOf: Int {
    if let fileResources = try? resourceValues(forKeys: [.fileSizeKey]),
       let fileSize = fileResources.fileSize {
      return fileSize
    }
    return 0
  }

  /// The content of the URL if one exists
  var contentType: String {
    #if canImport(UniformTypeIdentifiers)
      if #available(iOS 14.0, macOS 11.0, macCatalyst 14.0, tvOS 14.0, watchOS 7.0, *) {
        if let mimeType = UTType(filenameExtension: self.pathExtension)?.preferredMIMEType {
          return mimeType
        } else {
          return "application/octet-stream"
        }
      } else {
        return "application/octet-stream"
      }
    #else
      let fileExtension = UTTypeCreatePreferredIdentifierForTag(
        kUTTagClassFilenameExtension, pathExtension as CFString, nil
      )
      if let fileExt = fileExtension?.takeRetainedValue(), let mimeType = UTTypeCopyPreferredTagWithClass(
        fileExt,
        kUTTagClassMIMEType
      )?.takeRetainedValue() {
        return mimeType as String
      }
      return "application/octet-stream"
    #endif
  }

  internal func filenameWithoutExtension() -> String {
    // Default to last path if either path or extension are empty
    if pathExtension.isEmpty || lastPathComponent.isEmpty {
      return lastPathComponent
    }

    // pathExtension.count + 1 represents the extension and the assumed '.' seperator
    return String(lastPathComponent.prefix(lastPathComponent.count - (pathExtension.count + 1)))
  }
}
