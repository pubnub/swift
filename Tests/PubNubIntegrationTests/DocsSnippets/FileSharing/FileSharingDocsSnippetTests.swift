//
//  FileSharingDocsSnippetTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// Sample text has long print lines that must stay byte-identical, so line_length is off for this file.
// swiftlint:disable line_length

import Foundation
import PubNubSDK
import XCTest

/// Live tests for the file samples in `Snippets/Files/files.swift`.
///
/// Uploads and downloads go through the client's file session, which the request recorder does not see. Those tests
/// assert the printed result and the file on disk instead.
final class FileSharingDocsSnippetTests: XCTestCase {
  func test_PubNubInit_DemoConfiguration_ReportsConfiguredValues() throws {
    // Act
    // snippet.pubnub
    // Initializes a PubNub object with the configuration
    let pubnub = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId"
      )
    )

    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.configuration.publishKey, "demo")
    XCTAssertEqual(pubnub.configuration.subscribeKey, "demo")
    XCTAssertEqual(pubnub.configuration.userId, "myUniqueUserId")
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder)
  }

  func test_SendFile_PlaceholderLocalPath_UploadsEmptyFileNamedCatPicture() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    var uploaded: PubNubFile?
    docsCleanUpAfterTest("FileSharing: the file sent from the placeholder path") { done in
      guard let file = uploaded else {
        done(.success(()))
        return
      }
      pubnub.remove(fileId: file.fileId, filename: file.filename, channel: "my_channel") { done($0.map { _ in () }) }
    }
    let capture = docsCaptureStdout()

    // Act
    // snippet.send-file
    // Sends a File to a channel
    pubnub.send(
      .file(url: URL(fileURLWithPath: "/path/to/your/file.jpg")),
      channel: "my_channel",
      remoteFilename: "cat_picture.jpg",
      publishRequest: .init(additionalMessage: ["text": "Look at this photo!"], customMessageType: "yourCustomMessageType")
    ) { (fileTask: HTTPFileUploadTask) in
      print("The task \(fileTask.urlSessionTask.taskIdentifier) has started uploading; no need to call `resume()`")
      print("If needed, the `URLSessionUploadTask` can be accessed with `fileTask.urlSessionTask`")
      print("You can use `fileTask.progress` to populate a `UIProgressView`/`ProgressView`")
    } completion: { result in
      switch result {
      case let .success((task, file, publishedAt)):
        print("The file with an ID of \(file.fileId) was uploaded at \(publishedAt) timetoken)")
      case let .failure(error):
        print("An error occurred while uploading the file: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    let sent = docsWaitForPrint(containing: "The file with an ID of", in: capture)
    let text = capture.stop()

    XCTAssertTrue(sent, "FileSharing: the send sample printed no uploaded file ID. Captured: \(DocsRedact.redact(text))")
    let listed = docsSettled(
      "FileSharing: my_channel lists one cat_picture.jpg",
      read: { done in pubnub.listFiles(channel: "my_channel") { done($0) } },
      accept: { response in response.files.filter { $0.filename == "cat_picture.jpg" }.count == 1 }
    )
    let matching = (listed?.files ?? []).filter { $0.filename == "cat_picture.jpg" }
    uploaded = matching.first
    XCTAssertEqual(matching.count, 1)
    XCTAssertEqual(matching.first?.size, 0, "FileSharing: the file sent from the placeholder path is not empty")
  }

  func test_ListFiles_OneUploadedFile_PrintsFileCount() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    var uploaded: PubNubFile?
    docsCleanUpAfterTest("FileSharing: the file uploaded to my_channel") { done in
      guard let file = uploaded else {
        done(.success(()))
        return
      }
      pubnub.remove(fileId: file.fileId, filename: file.filename, channel: "my_channel") { done($0.map { _ in () }) }
    }
    let directory = try scratchDirectory()
    let picture = directory.appendingPathComponent("cat_picture.jpg")
    try Data("file contents".utf8).write(to: picture)
    let sent = try XCTUnwrap(docsSetUp("FileSharing: upload cat_picture.jpg to my_channel") { done in
      pubnub.send(.file(url: picture), channel: "my_channel", remoteFilename: "cat_picture.jpg") { _ in
      } completion: { done($0) }
    })
    uploaded = sent.file
    let listed = docsSettled(
      "FileSharing: my_channel lists one file",
      read: { done in pubnub.listFiles(channel: "my_channel") { done($0) } },
      accept: { $0.files.count == 1 }
    )
    XCTAssertNotNil(listed)

    let capture = docsCaptureStdout()

    // Act
    // snippet.list-files
    // Retrieve list of files uploaded to a channel
    pubnub.listFiles(channel: "my_channel") { result in
      switch result {
      case let .success(response):
        print("There are \(response.files.count) file(s) found")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("An error occurred while fetching the file list: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "There are 1 file(s) found", in: capture)
    let text = capture.stop()

    XCTAssertTrue(text.contains("There are 1 file(s) found"), "FileSharing: the file count was not printed. Captured: \(DocsRedact.redact(text))")
  }

  func test_GenerateFileDownloadURL_NamedFile_ReturnsDownloadPath() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub

    // Act
    // snippet.generate-file-download-url
    // Generate a download URL for a File
    let downloadURL = try? pubnub.generateFileDownloadURL(
      channel: "some-channel",
      fileId: "some-file-id",
      filename: "filename"
    )
    // snippet.end

    // Assert
    XCTAssertNotNil(downloadURL)
    XCTAssertEqual(downloadURL?.path.hasSuffix("/channels/some-channel/files/some-file-id/filename"), true)
  }

  func test_DownloadFile_PlaceholderFileId_WritesFileToDestination() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let scratch = try scratchDirectory()
    try FileManager.default.createDirectory(
      at: scratch.appendingPathComponent("your/download"), withIntermediateDirectories: true
    )
    let previousDirectory = FileManager.default.currentDirectoryPath
    _ = FileManager.default.changeCurrentDirectoryPath(scratch.path)
    addTeardownBlock {
      _ = FileManager.default.changeCurrentDirectoryPath(previousDirectory)
    }
    let capture = docsCaptureStdout()

    // Act
    // snippet.download-file
    // Replace `fileURL:` with your destination URL
    let requestFile = PubNubLocalFileBase(
      channel: "my_channel",
      fileId: "fileId-from-PubNub",
      fileURL: URL(fileURLWithPath: "your/download/url.png")
    )

    // Download the File to the specified URL
    pubnub.download(
      file: requestFile,
      toFileURL: requestFile.fileURL
    ) { (fileTask: HTTPFileDownloadTask) in
      print("The task \(fileTask.taskIdentifier) has started downloading; no need to call `resume()`")
      print("If needed, the `URLSessionUploadTask` can be accessed with `fileTask.urlSessionTask`")
      print("You can use `fileTask.progress` to populate a `UIProgressView`/`ProgressView`")
    } completion: { result in
      switch result {
      case let .success((task, newFile)):
        print("The file task \(task.taskIdentifier) downloaded successfully to \(newFile.fileURL), which might be different than \(requestFile.fileURL)")
        print("This also might mean that \(newFile.filename) could be different from \(newFile.remoteFilename)")
      case let .failure(error):
        print("An error occurred while downloading the file: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    let failed = docsWaitForPrint(containing: "An error occurred while downloading the file", in: capture)
    let text = capture.stop()

    XCTAssertTrue(failed, "FileSharing: the download printed no answer. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("NoSuchKey"), "FileSharing: the download did not fail with NoSuchKey. Captured: \(DocsRedact.redact(text))")
    XCTAssertFalse(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("your/download/url.png").path))
  }

  func test_DownloadFileResume_PlaceholderFileId_WritesFileToDestination() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let scratch = try scratchDirectory()
    try FileManager.default.createDirectory(
      at: scratch.appendingPathComponent("your/download"), withIntermediateDirectories: true
    )
    let previousDirectory = FileManager.default.currentDirectoryPath
    _ = FileManager.default.changeCurrentDirectoryPath(scratch.path)
    addTeardownBlock {
      _ = FileManager.default.changeCurrentDirectoryPath(previousDirectory)
    }
    let capture = docsCaptureStdout()

    // Act
    // snippet.download-file-resume
    // Assumes this is the portion of the File that was downloaded prior to the interruption.
    // See above documentation on how to obtain this data
    let resumeData = Data()

    // Replace `fileURL:` with your destination URL
    let fileToResume = PubNubLocalFileBase(
      channel: "my_channel",
      fileId: "fileId-from-PubNub",
      fileURL: URL(fileURLWithPath: "your/download/url.png")
    )

    // Resume the download of the File
    pubnub.download(
      file: fileToResume,
      toFileURL: fileToResume.fileURL,
      resumeData: resumeData
    ) { (fileTask: HTTPFileDownloadTask) in
      print("The task \(fileTask.urlSessionTask.taskIdentifier) has started downloading; no need to call `resume()`")
      print("If needed, the `URLSessionUploadTask` can be accessed with `fileTask.urlSessionTask`")
      print("You can use `fileTask.progress` to populate a `UIProgressView`/`ProgressView`")
    } completion: { result in
      switch result {
      case let .success((task, newFile)):
        print("The file task \(task.taskIdentifier) downloaded successfully to \(newFile.fileURL), which might be different than \(fileToResume.fileURL)")
        print("This also might mean that \(newFile.filename) could be different from \(newFile.remoteFilename)")
      case let .failure(error):
        print("An error occurred while downloading the file: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    let failed = docsWaitForPrint(containing: "An error occurred while downloading the file", in: capture)
    let text = capture.stop()

    XCTAssertTrue(failed, "FileSharing: the resumed download printed no answer. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("unsupported URL"), "FileSharing: the resumed download did not fail with unsupported URL. Captured: \(DocsRedact.redact(text))")
    XCTAssertFalse(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("your/download/url.png").path))
  }

  func test_RemoveFile_PlaceholderFileId_RemovesFileFromChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "File Management").count

    // Act
    // snippet.remove-file
    // Remove a File from a channel
    pubnub.remove(
      fileId: "id-of-a-file",
      filename: "example.png",
      channel: "my_channel"
    ) { result in
      switch result {
      case let .success(response):
        print("The file whose ID is \(response.fileId) was removed from \(response.channel)")
      case let .failure(error):
        print("An error occurred while removing the file: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("File Management", in: client.recorder, count: requests + 1)
    let removed = docsWaitForPrint(containing: "was removed from", in: capture)
    let text = capture.stop()

    XCTAssertTrue(removed, "FileSharing: the remove sample printed no confirmation. Captured: \(DocsRedact.redact(text))")
  }

  func test_PublishFile_PlaceholderFileId_PrintsTimetoken() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("FileSharing: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Publish").count

    // Act
    // snippet.publish-file-request
    // Assume this is a File that you want to publish to a channel
    let someFile = PubNubLocalFileBase(
      channel: "my_channel",
      fileId: "fileId-from-PubNub",
      fileURL: URL(fileURLWithPath: "path/to/example.png")
    )

    // Provides additional message that can be send during a File publish
    let publishRequest = PubNub.PublishFileRequest(
      additionalMessage: "Some additional message",
      customMessageType: "customMessageType"
    )

    // Publish the File to a channel
    pubnub.publish(
      file: someFile,
      request: publishRequest
    ) { result in
      switch result {
      case let .success(timetoken):
        print("File Successfully Published at: \(timetoken)")
      case let .failure(error):
        print("Error publishing file: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Publish", in: client.recorder, count: requests + 1)
    let published = docsWaitForPrint(containing: "File Successfully Published at", in: capture)
    let text = capture.stop()

    XCTAssertTrue(published, "FileSharing: the file publish printed no timetoken. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "FileSharing: my_channel holds the file message",
      read: { done in pubnub.fetchMessageHistory(for: ["my_channel"], includeCustomMessageType: true) { done($0) } },
      accept: { history in
        (history.messagesByChannel["my_channel"] ?? []).contains { message in
          (message.payload.codableValue.dictionaryOptional?["file"] as? [String: Any])?["id"] as? String == "fileId-from-PubNub"
        }
      }
    )
    let file = (stored?.messagesByChannel["my_channel"] ?? []).lazy
      .compactMap { $0.payload.codableValue.dictionaryOptional?["file"] as? [String: Any] }
      .first { $0["id"] as? String == "fileId-from-PubNub" }
    XCTAssertEqual(file?["id"] as? String, "fileId-from-PubNub")
    XCTAssertEqual(file?["name"] as? String, "example.png")
  }

// lint: compile-only builds its own demo client that makes a network call
  /// Compile-only: the region below builds its own `"demo"` client and downloads with it. No lane runs it.
  private func compileOnlyDownloadWithCustomSession() {
    // snippet.download-file-custom-url-session
    // Initialize a PubNub object with a custom URL session
    let pubNubWithCustomFileURLSession = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId"
      ),
      fileSession: URLSession(
        configuration: .init(),
        delegate: FileSessionManager(),
        delegateQueue: nil
      )
    )

    // Replace `fileURL:` with your destination URL
    let fileToDownload = PubNubLocalFileBase(
      channel: "my_channel",
      fileId: "fileId-from-PubNub",
      fileURL: URL(fileURLWithPath: "your/download/url.png")
    )

    // Download the File using a PubNub instance with a custom file session
    pubNubWithCustomFileURLSession.download(
      file: fileToDownload,
      toFileURL: fileToDownload.fileURL
    ) { (fileTask: HTTPFileDownloadTask) in
      print("The task \(fileTask.urlSessionTask.taskIdentifier) has started downloading; no need to call `resume()`")
      print("If needed, the `URLSessionUploadTask` can be accessed with `fileTask.urlSessionTask`")
      print("You can use `fileTask.progress` to populate a `UIProgressView`/`ProgressView` ")
    } completion: { result in
      switch result {
      case let .success((task, newFile)):
        print("The file task \(task.taskIdentifier) downloaded successfully to \(newFile.fileURL), which might be different than \(fileToDownload.fileURL)")
        print("This also might mean that \(newFile.filename) could be different from \(newFile.remoteFilename)")
      case let .failure(error):
        print("An error occurred while downloading the file: \(error.localizedDescription)")
      }
    }
    // snippet.end
    // lint: compile-only builds its own demo client that makes a network call. A live run would hit the public demo keyset
  }

  /// A directory outside the markers. The test removes it when it ends.
  private func scratchDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock {
      try? FileManager.default.removeItem(at: directory)
    }
    return directory
  }
}

// swiftlint:enable line_length
