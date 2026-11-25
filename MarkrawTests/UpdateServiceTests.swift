// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class UpdateServiceTests: XCTestCase {
    private typealias Configuration = UpdateService.Configuration
    private let feed = "https://github.com/makeinstall-dev/markraw/releases/latest/download/appcast.xml"
    private let key = "pfIShU4dEXqPd5ObYNfDBiQWcXozk7estwzTnF9BamQ="

    // A release build with an https feed and a public key runs the updater.
    func testReleaseBuildWithFeedAndKeyIsEnabled() {
        let config = Configuration(feedURL: feed, publicEDKey: key, isDebugBuild: false)
        XCTAssertTrue(config.isEnabled)
        XCTAssertEqual(config.feedURL?.absoluteString, feed)
        XCTAssertEqual(config.publicEDKey, key)
    }

    // No key (or the empty build-setting default) means no updater, so builds
    // without one never show Sparkle's "can't verify updates" error.
    func testMissingOrEmptyKeyIsDisabled() {
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: nil, isDebugBuild: false).isEnabled)
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: "", isDebugBuild: false).isEnabled)
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: "  \n", isDebugBuild: false).isEnabled)
    }

    func testMissingFeedIsDisabled() {
        XCTAssertFalse(Configuration(feedURL: nil, publicEDKey: key, isDebugBuild: false).isEnabled)
        XCTAssertFalse(Configuration(feedURL: "", publicEDKey: key, isDebugBuild: false).isEnabled)
    }

    func testNonHTTPSFeedsAreRejected() {
        XCTAssertFalse(Configuration(feedURL: "http://example.com/appcast.xml", publicEDKey: key, isDebugBuild: false).isEnabled)
        XCTAssertFalse(Configuration(feedURL: "file:///tmp/appcast.xml", publicEDKey: key, isDebugBuild: false).isEnabled)
        XCTAssertFalse(Configuration(feedURL: "not a url", publicEDKey: key, isDebugBuild: false).isEnabled)
    }

    // Debug builds never update themselves, even with a feed and a key.
    func testDebugBuildIsNeverEnabled() {
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: key, isDebugBuild: true).isEnabled)
    }

    // The test host is a debug build without a key, so the real bundle and the
    // shared service are off.
    func testTestHostIsDisabled() {
        XCTAssertFalse(Configuration(bundle: .main).isEnabled)
        XCTAssertFalse(UpdateService.shared.isEnabled)
    }

    func testDisabledServiceIsInert() {
        let service = UpdateService(configuration: Configuration(feedURL: nil, publicEDKey: nil, isDebugBuild: false))
        XCTAssertFalse(service.isEnabled)
        XCTAssertFalse(service.canCheckForUpdates)
        XCTAssertFalse(service.automaticallyChecksForUpdates)
        service.checkForUpdates() // no controller: must not crash or show UI
    }
}
