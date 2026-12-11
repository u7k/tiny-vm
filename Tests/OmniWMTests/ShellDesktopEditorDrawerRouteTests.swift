// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import Foundation
@testable import OmniWM
import XCTest

@MainActor
extension ShellDesktopEditorTests {
    func testLegacyDrawerRouteReturnsToBarFromEitherSurface() async throws {
        let fixture = try await fixture()
        let navigation = SettingsNavigationModel()
        navigation.proceed(to: SettingsRoute(section: .styles))
        fixture.editor.attach(navigation)
        defer { fixture.editor.detach() }
        for start in [ShellDesktopEditor.Surface.bar, .island] {
            _ = await fixture.editor.selectSurface(start)
            navigation.request(SettingsRoute(section: .styles, tab: "drawers", itemID: "tools"))
            await fixture.editor.open(navigation.route)
            XCTAssertEqual(fixture.editor.surface, .bar)
            XCTAssertNil(fixture.editor.selectedWidget)
            XCTAssertEqual(navigation.route, SettingsRoute(section: .styles))
        }
    }
}
