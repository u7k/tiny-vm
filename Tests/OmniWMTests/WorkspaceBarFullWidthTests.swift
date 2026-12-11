// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit
@testable import OmniWM
import XCTest

@MainActor
final class WorkspaceBarFullWidthTests: XCTestCase {
    private func monitor(notch: ClosedRange<CGFloat>? = nil) -> Monitor {
        Monitor(
            id: .init(displayId: 7),
            displayId: 7,
            frame: CGRect(x: 100, y: 0, width: 1512, height: 982),
            visibleFrame: CGRect(x: 160, y: 60, width: 1452, height: 890),
            hasNotch: notch != nil,
            notchRange: notch,
            name: "Built-in"
        )
    }

    func testRetiredWidthSettingsKeepCompactGeometryAndPreserveOtherKeys() throws {
        var export = SettingsExport.defaults()
        export.workspaceBar.notchMode = .off
        export.monitorBarSettings = [MonitorBarSettings(monitorName: "Built-in")]
        let canonical = String(decoding: try SettingsTOMLCodec.encode(export), as: UTF8.self)
        let legacy = canonical
            .replacingOccurrences(of: "[workspaceBar]", with: "[workspaceBar]\nfullWidth = true\nfullWidthNotchMode = \"splitAroundNotch\"")
            .replacingOccurrences(of: "[[monitorBarOverrides]]", with: "[[monitorBarOverrides]]\nfullWidth = true\nfutureSetting = \"keep\"")
        let source = Data(legacy.utf8)
        let decoded = try SettingsTOMLCodec.decode(source)
        let saved = String(decoding: try SettingsTOMLCodec.encode(decoded, preservingUnknownKeysFrom: source), as: UTF8.self)
        XCTAssertFalse(saved.contains("fullWidth"))
        XCTAssertTrue(saved.contains("futureSetting"))

        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("""
        [profiles.default.workspaceBar]
        fullWidth = true
        fullWidthNotchMode = "leftOfNotch"
        notchMode = "off"
        """.utf8).write(to: root.appendingPathComponent("shell.toml"))
        let settings = WorkspaceBarSettings()
        settings.applyIdentity(decoded.workspaceBar)
        settings.profileOverride = try XCTUnwrap(ShellConfig.load(shellDirectory: root)?.barOverride)
        let screen = monitor()
        let resolved = settings.resolved(for: screen)
        let frame = WorkspaceBarGeometry.resolve(monitor: screen, resolved: resolved, isVisible: true)
            .frame(fittingLength: 100, monitor: screen, resolved: resolved)
        XCTAssertEqual(frame.width, 100)
        XCTAssertEqual(frame.midX, screen.frame.midX)
    }
}
