// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

@testable import OmniWM
import IOKit.hidsystem
import XCTest

@MainActor
final class LaunchPermissionsTests: XCTestCase {
    private final class State {
        var accessibilityGranted = false
        var inputMonitoringStatus = kIOHIDAccessTypeUnknown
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
                    state.inputMonitoringStatus = input ? kIOHIDAccessTypeGranted : kIOHIDAccessTypeDenied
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
        XCTAssertEqual(state.requested, [.screenRecording, .inputMonitoring])
        state.accessibilityGranted = true
        state.screenRecordingGranted = true
        model.refresh()
        XCTAssertTrue(model.snapshot.accessibilityGranted)
        XCTAssertTrue(model.snapshot.screenRecordingGranted)
        XCTAssertFalse(model.snapshot.inputMonitoringGranted)
        state.inputMonitoringStatus = kIOHIDAccessTypeGranted
        model.refresh()
        XCTAssertTrue(model.snapshot.allGranted)
        state.accessibilityGranted = false
        model.refresh()
        XCTAssertFalse(model.snapshot.accessibilityGranted)
    }

    func testOpeningPermissionsOnlyRequestsUndeterminedInputMonitoring() {
        let state = State()
        let model = LaunchPermissionsModel(environment: environment(state))
        model.requestInputMonitoringIfUndetermined()
        state.inputMonitoringStatus = kIOHIDAccessTypeDenied
        model.refresh()
        model.requestInputMonitoringIfUndetermined()
        state.inputMonitoringStatus = kIOHIDAccessTypeGranted
        model.requestInputMonitoringIfUndetermined()
        XCTAssertEqual(state.requested, [.inputMonitoring])
    }

    private func environment(_ state: State) -> LaunchPermissionEnvironment {
        LaunchPermissionEnvironment(
            accessibilityGranted: { state.accessibilityGranted },
            requestAccessibility: { state.requested.append(.accessibility) },
            inputMonitoringStatus: { state.inputMonitoringStatus },
            requestInputMonitoring: { state.requested.append(.inputMonitoring) },
            screenRecordingGranted: { state.screenRecordingGranted },
            requestScreenRecording: { state.requested.append(.screenRecording) }
        )
    }
}
