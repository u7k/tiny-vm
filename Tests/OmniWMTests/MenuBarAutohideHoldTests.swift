// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit
@testable import OmniWM
import XCTest

@MainActor
final class FakeMenuBarAutohide {
    var preference: Bool? = false
    var succeeds = true
    var writesWhenFailing = false
    var calls: [Bool?] = []
    var nativeAutohide = false

    var system: MenuBarAutohideHold.System {
        MenuBarAutohideHold.System(
            preference: { self.preference },
            apply: { value in
                self.calls.append(value)
                if self.succeeds || self.writesWhenFailing {
                    self.preference = value
                }
                if self.succeeds {
                    self.nativeAutohide = value == true
                }
                return self.succeeds
            }
        )
    }
}

@MainActor
final class MenuBarAutohideHoldTests: XCTestCase {
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func store() -> RuntimeStateStore {
        RuntimeStateStore(directory: directory, deferSaves: false)
    }

    func testStartupRestoresLegacyFullWidthHoldAndRespectsSubsequentPreferenceChanges() {
        for current in [nil, false, true] {
            let menuBar = FakeMenuBarAutohide()
            menuBar.preference = current
            let state = store()
            state.menuBarHideHold = MenuBarHideHold(previous: false)

            _ = MenuBarAutohideHold(system: menuBar.system, runtimeState: state)

            XCTAssertEqual(menuBar.preference, current == true ? false : current)
            XCTAssertNil(state.menuBarHideHold)
        }
    }

    func testMenuAccessJournalsFullVisibilityChangeAndRestoresAllOriginalPreferences() {
        for preference in [nil, false, true] {
            let menuBar = FakeMenuBarAutohide()
            menuBar.preference = preference
            let state = store()
            state.menuBarHideHold = nil
            let hold = MenuBarAutohideHold(system: menuBar.system, runtimeState: state)

            XCTAssertTrue(hold.setMenuAccess(true))
            XCTAssertTrue(hold.setMenuAccess(true))
            XCTAssertFalse(menuBar.nativeAutohide)
            XCTAssertEqual(menuBar.preference, false)
            XCTAssertEqual(store().menuBarHideHold, MenuBarHideHold(previous: preference, temporarilyVisible: true))
            XCTAssertTrue(hold.setMenuAccess(false))
            XCTAssertTrue(hold.setMenuAccess(false))

            XCTAssertEqual(menuBar.nativeAutohide, preference == true)
            XCTAssertEqual(menuBar.preference, preference)
            XCTAssertEqual(menuBar.calls, [false, preference])
            XCTAssertNil(store().menuBarHideHold)
        }
    }

    func testExternalPreferenceChangeDuringMenuAccessSupersedesUnchangedBarPolicy() {
        for external in [nil, true] {
            let menuBar = FakeMenuBarAutohide()
            let state = store()
            state.menuBarHideHold = nil
            let hold = MenuBarAutohideHold(system: menuBar.system, runtimeState: state)
            XCTAssertTrue(hold.setMenuAccess(true))
            menuBar.preference = external
            XCTAssertTrue(hold.setMenuAccess(false))

            XCTAssertEqual(menuBar.nativeAutohide, external == true)
            XCTAssertEqual(menuBar.preference, external)
            XCTAssertEqual(menuBar.calls, [false, external])
            XCTAssertNil(state.menuBarHideHold)
        }
    }

    func testStartupRestoresInterruptedMenuAccess() {
        for previous in [nil, false, true] {
            let menuBar = FakeMenuBarAutohide()
            menuBar.preference = false
            let state = store()
            state.menuBarHideHold = MenuBarHideHold(previous: previous, temporarilyVisible: true)

            _ = MenuBarAutohideHold(system: menuBar.system, runtimeState: state)

            XCTAssertEqual(menuBar.preference, previous)
            XCTAssertEqual(menuBar.calls, [previous])
            XCTAssertNil(store().menuBarHideHold)
        }
    }

    func testStartupKeepsExternalChangeAfterInterruptedMenuAccess() {
        let menuBar = FakeMenuBarAutohide()
        menuBar.preference = true
        let state = store()
        state.menuBarHideHold = MenuBarHideHold(previous: false, temporarilyVisible: true)

        _ = MenuBarAutohideHold(system: menuBar.system, runtimeState: state)

        XCTAssertEqual(menuBar.preference, true)
        XCTAssertEqual(menuBar.calls, [true])
        XCTAssertNil(store().menuBarHideHold)
    }

    func testFailedMenuAccessPreservesTheOriginalPreference() {
        for writesWhenFailing in [false, true] {
            let menuBar = FakeMenuBarAutohide()
            menuBar.preference = true
            let state = store()
            state.menuBarHideHold = nil
            let hold = MenuBarAutohideHold(system: menuBar.system, runtimeState: state)
            menuBar.succeeds = false
            menuBar.writesWhenFailing = writesWhenFailing
            XCTAssertFalse(hold.setMenuAccess(true))
            XCTAssertEqual(menuBar.preference, true)
            menuBar.succeeds = true
            _ = MenuBarAutohideHold(system: menuBar.system, runtimeState: state)
            XCTAssertEqual(menuBar.preference, true)
            XCTAssertNil(state.menuBarHideHold)
        }
    }

    func testABarFillingLeftOfTheNotchCoversTheAppMenusButKeepsTheMenuBar() {
        let notched = Monitor(
            id: .init(displayId: 9),
            displayId: 9,
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 950),
            hasNotch: true,
            notchRange: 656 ... 856,
            name: "Notched"
        )
        let settings = WorkspaceBarSettings()
        settings.notchMode = .fillLeftOfNotch
        XCTAssertTrue(WorkspaceBarManager.coversAppMenus(settings.resolved(for: notched)))
        settings.notchMode = .rightOfNotch
        XCTAssertFalse(WorkspaceBarManager.coversAppMenus(settings.resolved(for: notched)))
    }

}
