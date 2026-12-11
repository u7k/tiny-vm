// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
// Modified by tinyvm on 2026-12-07.

import Foundation
@testable import OmniWM
import XCTest

final class OmniWMStoragePathsTests: XCTestCase {
    func testOnlySupportedDevBundleUsesDevDirectories() {
        let home = URL(fileURLWithPath: "/Users/contributor", isDirectory: true)
        let cases: [(String?, String)] = [
            (nil, "tiny-vm"),
            ("com.uygurk.tinyvm", "tiny-vm"),
            ("com.example.Other.dev", "tiny-vm"),
            ("com.uygurk.tinyvm.dev", "tiny-vm-dev")
        ]

        for (bundleIdentifier, directory) in cases {
            let paths = OmniWMStoragePaths.resolve(
                environment: [:],
                homeDirectory: home,
                bundleIdentifier: bundleIdentifier
            )
            let configName = directory.replacingOccurrences(of: "tiny-vm", with: "tinyvm")
            XCTAssertEqual(paths.configDirectory.path, "/Users/contributor/.config/\(configName)")
            XCTAssertEqual(paths.stateDirectory.path, "/Users/contributor/.local/state/\(directory)")
            XCTAssertEqual(paths.diagnosticsDirectory.path, "/Users/contributor/.local/state/\(directory)/diagnostics")
        }
    }

    func testAbsoluteXDGOverridesKeepReleaseAndDevSeparate() {
        for (bundleIdentifier, directory) in [("com.uygurk.tinyvm", "tiny-vm"), ("com.uygurk.tinyvm.dev", "tiny-vm-dev")] {
            let paths = OmniWMStoragePaths.resolve(
                environment: ["XDG_CONFIG_HOME": "/custom/config/", "XDG_STATE_HOME": "/custom/state/"],
                homeDirectory: URL(fileURLWithPath: "/Users/contributor", isDirectory: true),
                bundleIdentifier: bundleIdentifier
            )

            let configName = directory.replacingOccurrences(of: "tiny-vm", with: "tinyvm")
            XCTAssertEqual(paths.configDirectory.path, "/custom/config/\(configName)")
            XCTAssertEqual(paths.stateDirectory.path, "/custom/state/\(directory)")
        }
    }

    func testLegacyConfigurationDirectoryLinkIsMovedWithoutReplacingExistingSettings() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: base) }
        let dotfiles = base.appendingPathComponent("dotfiles", isDirectory: true)
        try fm.createDirectory(at: dotfiles, withIntermediateDirectories: true)
        try Data("personal".utf8).write(to: dotfiles.appendingPathComponent("settings.toml"))
        let old = base.appendingPathComponent("tiny-vm")
        try fm.createSymbolicLink(atPath: old.path, withDestinationPath: "dotfiles")

        func load() -> URL {
            OmniWMStoragePaths.resolve(environment: ["XDG_CONFIG_HOME": base.path], migrateLegacyConfig: true)
                .configDirectory
        }

        let current = load()
        XCTAssertEqual(current.lastPathComponent, "tinyvm")
        XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: current.path), "dotfiles")
        XCTAssertFalse(fm.fileExists(atPath: old.path))
        try fm.createDirectory(at: old, withIntermediateDirectories: false)
        XCTAssertEqual(load(), current)
        XCTAssertTrue(fm.fileExists(atPath: old.path))
        XCTAssertEqual(try String(contentsOf: current.appendingPathComponent("settings.toml"), encoding: .utf8), "personal")
    }

    func testInvalidXDGOverridesUseDefaultBaseDirectories() {
        for bundleIdentifier in ["com.uygurk.tinyvm", "com.uygurk.tinyvm.dev"] {
            for invalidPath in ["", "relative/path", "~/custom"] {
                let home = URL(fileURLWithPath: "/Users/contributor", isDirectory: true)
                let paths = OmniWMStoragePaths.resolve(
                    environment: ["XDG_CONFIG_HOME": invalidPath, "XDG_STATE_HOME": invalidPath],
                    homeDirectory: home,
                    bundleIdentifier: bundleIdentifier
                )
                let defaults = OmniWMStoragePaths.resolve(
                    environment: [:],
                    homeDirectory: home,
                    bundleIdentifier: bundleIdentifier
                )

                XCTAssertEqual(paths, defaults, invalidPath)
            }
        }
    }

    @MainActor
    func testReleaseAndDevPersistSettingsAndStateIndependently() throws {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("OmniWMStoragePathsTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let releasePaths = OmniWMStoragePaths.resolve(environment: [:], homeDirectory: home)
        let devPaths = OmniWMStoragePaths.resolve(
            environment: [:],
            homeDirectory: home,
            bundleIdentifier: "com.uygurk.tinyvm.dev"
        )
        let releaseSettings = SettingsFilePersistence(
            directory: releasePaths.configDirectory, startWatching: false, deferSaves: false
        )
        let devSettings = SettingsFilePersistence(
            directory: devPaths.configDirectory, startWatching: false, deferSaves: false
        )
        var releaseExport = releaseSettings.load()
        releaseExport.gaps.size = 12
        try releaseSettings.saveImmediately(releaseExport)
        var devExport = devSettings.load()
        devExport.gaps.size = 24
        try devSettings.saveImmediately(devExport)

        XCTAssertEqual(releaseSettings.load().gaps.size, 12)
        XCTAssertEqual(devSettings.load().gaps.size, 24)

        let releaseState = RuntimeStateStore(directory: releasePaths.stateDirectory, deferSaves: false)
        releaseState.updaterSkippedReleaseTag = "release"
        let devState = RuntimeStateStore(directory: devPaths.stateDirectory, deferSaves: false)
        XCTAssertNil(devState.updaterSkippedReleaseTag)
        devState.updaterSkippedReleaseTag = "dev"

        XCTAssertEqual(
            RuntimeStateStore(directory: releasePaths.stateDirectory, deferSaves: false).updaterSkippedReleaseTag,
            "release"
        )
        XCTAssertEqual(
            RuntimeStateStore(directory: devPaths.stateDirectory, deferSaves: false).updaterSkippedReleaseTag,
            "dev"
        )
    }
}
