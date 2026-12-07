// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

@testable import OmniWM
import XCTest

@MainActor
final class LaunchPermissionsTests: XCTestCase {
    private final class State {
        var accessibilityGranted = false
        var inputMonitoringGranted = false
        var screenRecordingGranted = false
        var requested: [LaunchPermissionKind] = []
    }

    func testOnlyAllThreeGrantsAllowStartup() {
        let state = State()
        let model = LaunchPermissionsModel(environment: environment(state))
        for ax in [false, true] {
            for input in [false, true] {
                for screen in [false, true] {
                    state.accessibilityGranted = ax
                    state.inputMonitoringGranted = input
                    state.screenRecordingGranted = screen
                    let ready = ax && input && screen
                    XCTAssertEqual(model.confirmStart(), ready)
                    XCTAssertEqual(model.needsPrompt, !ready)
                }
            }
        }
    }

    func testRequestRoutesToSelectedPermissionAndRefreshes() {
        let state = State()
        let model = LaunchPermissionsModel(environment: environment(state))

        model.request(.screenRecording)
        model.request(.inputMonitoring)
        XCTAssertTrue(state.requested.isEmpty)
        XCTAssertEqual(model.snapshot.nextPermission, .accessibility)
        state.accessibilityGranted = true
        model.request(.inputMonitoring)
        XCTAssertEqual(state.requested, [.inputMonitoring])
        XCTAssertFalse(model.snapshot.inputMonitoringGranted)

        state.inputMonitoringGranted = true
        model.refresh()
        XCTAssertEqual(model.snapshot.nextPermission, .screenRecording)
        model.request(.screenRecording)
        XCTAssertEqual(state.requested, [.inputMonitoring, .screenRecording])
        state.accessibilityGranted = false
        model.refresh()
        XCTAssertEqual(model.snapshot.nextPermission, .accessibility)
    }

    private func environment(_ state: State) -> LaunchPermissionEnvironment {
        LaunchPermissionEnvironment(
            accessibilityGranted: { state.accessibilityGranted },
            requestAccessibility: { state.requested.append(.accessibility) },
            inputMonitoringGranted: { state.inputMonitoringGranted },
            requestInputMonitoring: { state.requested.append(.inputMonitoring) },
            screenRecordingGranted: { state.screenRecordingGranted },
            requestScreenRecording: { state.requested.append(.screenRecording) }
        )
    }
}
