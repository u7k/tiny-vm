// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit
@testable import OmniWM
import SwiftUI
import XCTest

#if OMNIWM_LIVE_CHECKS

    @MainActor
    extension SettingsUIRenderTests {
        func testSharedWidgetLibraryRendersEachTargetAtBothWindowClasses() async throws {
            try requireNativeRendering()
            let fixture = try Fixture()
            try await fixture.prepare()
            do {
                let configuration = fixture.controller.workspaceBarManager.shellConfiguration
                let editor = ShellDesktopEditor(
                    configuration: configuration, settings: fixture.settings, controller: fixture.controller
                )
                await editor.reload()
                for windowClass in windowClasses {
                    for target in [ShellDesktopEditor.LibraryTarget.bar, .island] {
                        try await render(
                            ShellWidgetLibrary(editor: editor, target: target, query: "Time in the places"),
                            fixture: fixture, windowClass: windowClass,
                            name: "settings-library-\(target == .bar ? "bar" : "island")-\(windowClass.suffix)",
                            requiredText: [
                                target == .bar ? String(localized: "Add Widget") :
                                    String(localized: "Add Island Widget"),
                                target == .bar ? String(localized: "World Clock") : String(localized: "Clock"),
                                String(localized: "Time in the places you choose.")
                            ]
                        )
                    }
                }
            } catch {
                await fixture.close()
                throw error
            }
            await fixture.close()
        }
    }
#endif
