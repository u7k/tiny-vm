// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

@testable import OmniWM
import OmniWMIPC
import XCTest

final class CommandPaletteModeActionContractTests: XCTestCase {
    func testRetiredPaletteActionsAreAbsentFromHotkeys() {
        let ids = ["openCommandPalette"] + IPCCommandPaletteMode.allCases.map { "openCommandPalette." + $0.rawValue }
        for id in ids {
            XCTAssertNil(ActionCatalog.spec(for: id))
            XCTAssertFalse(HotkeyBindingRegistry.defaults().contains { $0.id == id })
        }
    }
}
