// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
// Modified by tinyvm on 2026-12-07.

import Darwin
import Foundation

struct OmniWMStoragePaths: Equatable {
    let configDirectory: URL
    let stateDirectory: URL

    static let live = resolve(bundleIdentifier: Bundle.main.bundleIdentifier, migrateLegacyConfig: true)

    var diagnosticsDirectory: URL {
        stateDirectory.appendingPathComponent("diagnostics", isDirectory: true)
    }

    static func resolve(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        bundleIdentifier: String? = nil,
        migrateLegacyConfig: Bool = false
    ) -> OmniWMStoragePaths {
        let homeDirectory = homeDirectory.standardizedFileURL
        let suffix = bundleIdentifier == "com.uygurk.tinyvm.dev" ? "-dev" : ""
        let legacyName = "tiny-vm" + suffix
        let configBase = baseDirectory(
            environmentKey: "XDG_CONFIG_HOME",
            fallbackBase: homeDirectory.appendingPathComponent(".config", isDirectory: true),
            environment: environment
        )
        var config = configBase.appendingPathComponent("tinyvm" + suffix, isDirectory: true)
        if migrateLegacyConfig {
            let legacy = configBase.appendingPathComponent(legacyName, isDirectory: true)
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: legacy.path, isDirectory: &isDirectory), isDirectory.boolValue,
               renamex_np(legacy.path, config.path, UInt32(RENAME_EXCL)) != 0, errno != EEXIST, errno != ENOENT {
                // Keep using existing settings when the config parent cannot be renamed within.
                config = legacy
            }
        }
        return OmniWMStoragePaths(
            configDirectory: config,
            stateDirectory: directory(
                environmentKey: "XDG_STATE_HOME",
                fallbackBase: homeDirectory.appendingPathComponent(".local/state", isDirectory: true),
                environment: environment,
                directoryName: legacyName
            )
        )
    }

    private static func directory(
        environmentKey: String,
        fallbackBase: URL,
        environment: [String: String],
        directoryName: String
    ) -> URL {
        baseDirectory(
            environmentKey: environmentKey,
            fallbackBase: fallbackBase,
            environment: environment
        )
        .appendingPathComponent(directoryName, isDirectory: true)
        .standardizedFileURL
    }

    private static func baseDirectory(
        environmentKey: String,
        fallbackBase: URL,
        environment: [String: String]
    ) -> URL {
        guard let path = environment[environmentKey], path.hasPrefix("/") else {
            return fallbackBase.standardizedFileURL
        }

        return URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
    }
}
