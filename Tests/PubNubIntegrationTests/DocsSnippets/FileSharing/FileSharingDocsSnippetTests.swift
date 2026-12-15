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

// snippet.import
import PubNubSDK
import Foundation

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

import XCTest

/// Live tests for the file samples of the docs.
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
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
  }

  func test_SendFile_LocalTextFile_UploadsFileWithContentLength() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    var uploaded: PubNubFile?
    docsCleanUpAfterTest("FileSharing: the file sent from a local text file") { done in
      guard let file = uploaded else {
        done(.success(()))
        return
      }
      pubnub.remove(fileId: file.fileId, filename: file.filename, channel: "my_channel") { done($0.map { _ in () }) }
    }
    let capture = docsCaptureStdout()

    // Act
    // snippet.send-file
    // Create a local file to send
    let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("example.txt")

    do {
      try Data("Hello from PubNub".utf8).write(to: fileURL)

      // Sends a File to a channel
      pubnub.send(
        .file(url: fileURL),
        channel: "my_channel",
        remoteFilename: "example.txt",
        publishRequest: .init(additionalMessage: ["text": "Look at this file!"], customMessageType: "yourCustomMessageType"),
        uploadTask: { (fileTask: HTTPFileUploadTask) in
          print("The task \(fileTask.urlSessionTask.taskIdentifier) has started uploading; no need to call `resume()`")
        },
        completion: { result in
          switch result {
          case let .success((_, file, publishedAt)):
            print("The file with an ID of \(file.fileId) was uploaded at \(publishedAt)")
          case let .failure(error):
            print("An error occurred while uploading the file: \(error.localizedDescription)")
          }
        }
      )
    } catch {
      print("The file could not be created, so nothing was sent: \(error.localizedDescription)")
    }
    // snippet.end

    // Assert
    let sent = docsWaitForPrint(containing: "The file with an ID of", in: capture)
    let text = capture.stop()

    XCTAssertTrue(sent, "FileSharing: the send sample printed no uploaded file ID. Captured: \(DocsRedact.redact(text))")
    let listed = docsSettled(
      "FileSharing: my_channel lists example.txt with 17 bytes",
      read: { done in pubnub.listFiles(channel: "my_channel") { done($0) } },
      accept: { response in response.files.contains { $0.filename == "example.txt" && $0.size == 17 } }
    )
    uploaded = (listed?.files ?? []).first { $0.filename == "example.txt" && $0.size == 17 }
    XCTAssertNotNil(uploaded)
    XCTAssertEqual(uploaded?.size, 17)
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
    let sent = try XCTUnwrap(docsSetUp("FileSharing: upload cat_picture.jpg to my_channel", retry: .nonIdempotent) { done in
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

  func test_DownloadFile_UploadedTextFile_WritesStoredCopy() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    var uploaded: PubNubFile?
    docsCleanUpAfterTest("FileSharing: the file uploaded for the download") { done in
      guard let file = uploaded else {
        done(.success(()))
        return
      }
      pubnub.remove(fileId: file.fileId, filename: file.filename, channel: "my_channel") { done($0.map { _ in () }) }
    }
    let downloadedCopy = FileManager.default.temporaryDirectory.appendingPathComponent("downloaded-example.txt")
    if FileManager.default.fileExists(atPath: downloadedCopy.path) {
      try FileManager.default.removeItem(at: downloadedCopy)
    }
    addTeardownBlock {
      try? FileManager.default.removeItem(at: downloadedCopy)
    }
    let capture = docsCaptureStdout()

    // Act
    // snippet.download-file
    // Create a local file, send it, then download the copy the service stored
    let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("example.txt")
    let downloadURL = FileManager.default.temporaryDirectory.appendingPathComponent("downloaded-example.txt")

    do {
      try Data("Hello from PubNub".utf8).write(to: fileURL)

      pubnub.send(
        .file(url: fileURL),
        channel: "my_channel",
        remoteFilename: "example.txt",
        completion: { result in
          switch result {
          case let .success((_, file, _)):
            // Download the file using the file ID the service returned
            pubnub.download(
              file: file,
              toFileURL: downloadURL,
              completion: { result in
                switch result {
                case let .success((_, newFile)):
                  print("The file downloaded successfully to \(newFile.fileURL)")
                case let .failure(error):
                  print("An error occurred while downloading the file: \(error.localizedDescription)")
                }
              }
            )
          case let .failure(error):
            print("An error occurred while uploading the file: \(error.localizedDescription)")
          }
        }
      )
    } catch {
      print("The file could not be created, so nothing was sent: \(error.localizedDescription)")
    }
    // snippet.end

    // Assert
    let downloaded = docsWaitForPrint(containing: "The file downloaded successfully to", in: capture, timeout: 60)
    let text = capture.stop()

    XCTAssertTrue(downloaded, "FileSharing: the download printed no success. Captured: \(DocsRedact.redact(text))")
    XCTAssertEqual(try Data(contentsOf: downloadedCopy), Data("Hello from PubNub".utf8))
    let listed = docsSettled(
      "FileSharing: my_channel lists example.txt with 17 bytes",
      read: { done in pubnub.listFiles(channel: "my_channel") { done($0) } },
      accept: { response in response.files.contains { $0.filename == "example.txt" && $0.size == 17 } }
    )
    uploaded = (listed?.files ?? []).first { $0.filename == "example.txt" && $0.size == 17 }
    XCTAssertNotNil(uploaded)
  }

  func test_DownloadFileResume_LargeUpload_WritesResumedCopy() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    var uploaded: PubNubFile?
    docsCleanUpAfterTest("FileSharing: the 5 MB file uploaded for the resumed download") { done in
      guard let file = uploaded else {
        done(.success(()))
        return
      }
      pubnub.remove(fileId: file.fileId, filename: file.filename, channel: "my_channel") { done($0.map { _ in () }) }
    }
    let expectedSize = 5 * 1024 * 1024
    let payload = Data(count: expectedSize)
    let interruptedCopy = FileManager.default.temporaryDirectory.appendingPathComponent("interrupted-example.bin")
    let resumedCopy = FileManager.default.temporaryDirectory.appendingPathComponent("downloaded-example.bin")
    for copy in [interruptedCopy, resumedCopy] {
      if FileManager.default.fileExists(atPath: copy.path) {
        try FileManager.default.removeItem(at: copy)
      }
      addTeardownBlock {
        try? FileManager.default.removeItem(at: copy)
      }
    }

    // Upload the 5 MB payload, so there is a download large enough to cancel while it runs
    let sent = try XCTUnwrap(docsSetUp("FileSharing: upload the 5 MB payload as large-example.bin", retry: .nonIdempotent) { done in
      pubnub.send(.data(payload, contentType: "application/octet-stream"), channel: "my_channel", remoteFilename: "large-example.bin") { _ in
      } completion: { done($0) }
    })
    uploaded = sent.file
    let uploadedFile = sent.file

    // Start a download of the upload, and keep its task so it can be cancelled
    var interrupted: HTTPFileDownloadTask?
    pubnub.download(
      file: uploadedFile,
      toFileURL: interruptedCopy,
      downloadTask: { interrupted = $0 },
      completion: nil
    )
    let received = docsWaitUntil("the interrupted download has received bytes") {
      (interrupted?.progress.completedUnitCount ?? 0) > 0
    }
    XCTAssertTrue(received, "FileSharing: the download received no bytes before it was cancelled")
    let download = try XCTUnwrap(interrupted, "FileSharing: the download task was not handed back by download(file:toFileURL:)")

    // Cancel the download, and keep the data that resumes it
    var producedResumeData: Data?
    let cancelled = XCTestExpectation(description: "cancel(byProducingResumeData:) called back")
    download.cancel(byProducingResumeData: { data in
      producedResumeData = data
      cancelled.fulfill()
    })
    XCTAssertEqual(
      XCTWaiter().wait(for: [cancelled], timeout: 30),
      .completed,
      "FileSharing: cancel(byProducingResumeData:) never called back"
    )
    let resumeData = try XCTUnwrap(
      producedResumeData,
      "FileSharing: cancel(byProducingResumeData:) produced no resume data, so the download cannot be resumed"
    )

    // The file to resume is the uploaded file, with a fresh local URL to download it to
    let fileToResume = PubNubLocalFileBase(
      channel: uploadedFile.channel,
      fileId: uploadedFile.fileId,
      filename: uploadedFile.filename,
      size: uploadedFile.size,
      contentType: uploadedFile.contentType,
      fileURL: resumedCopy
    )
    let capture = docsCaptureStdout()

    // Act
    // snippet.download-file-resume
    // resumeData is the data that cancel(byProducingResumeData:) gave you when your app cancelled an earlier download
    // fileToResume is the file of that download, with the destination URL to download it to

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
    docsWaitUntil("download-file-resume printed its final outcome", timeout: 60) {
      let captured = capture.text
      return captured.contains("downloaded successfully to")
        || captured.contains("An error occurred while downloading the file")
    }
    let text = capture.stop()

    XCTAssertTrue(
      text.contains("downloaded successfully to"),
      "FileSharing: the resumed download did not print success. Captured: \(DocsRedact.redact(text))"
    )
    let bytes = try Data(contentsOf: fileToResume.fileURL)
    XCTAssertEqual(bytes.count, expectedSize, "FileSharing: the resumed copy is not 5 MB. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(bytes == payload, "FileSharing: the resumed copy does not match the uploaded payload byte for byte")
  }

  func test_RemoveFile_PlaceholderFileId_RemovesFileFromChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("File Management", in: client.recorder, since: recorderMark)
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

    // Act
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("Publish", in: client.recorder, since: recorderMark)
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
