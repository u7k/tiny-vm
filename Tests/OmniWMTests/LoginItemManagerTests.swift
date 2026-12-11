// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

@testable import OmniWM
import ServiceManagement
import XCTest

@MainActor
final class LoginItemManagerTests: XCTestCase {
    private struct StubError: LocalizedError {
        var errorDescription: String? {
            "registration denied"
        }
    }

    private final class FakeLoginItemService: LoginItemService {
        var status: SMAppService.Status = .notRegistered
        var registerCalls = 0
        var unregisterCalls = 0
        var errorToThrow: Error?

        func register() throws {
            registerCalls += 1
            if let errorToThrow { throw errorToThrow }
            status = .enabled
        }

        func unregister() throws {
            unregisterCalls += 1
            if let errorToThrow { throw errorToThrow }
            status = .notRegistered
        }
    }

    private func withFreshDefaults(_ check: (UserDefaults) throws -> Void) throws {
        let domain = "LoginItemManagerTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        try check(defaults)
    }

    func testFirstLaunchRegistersOnceAndHonorsLaterOptOut() throws {
        try withFreshDefaults { defaults in
            let service = FakeLoginItemService()
            let manager = LoginItemManager(service: service)
            manager.applyFirstLaunchDefault(defaults: defaults)
            XCTAssertTrue(manager.isEnabled)
            XCTAssertEqual(service.registerCalls, 1)

            manager.setEnabled(false)
            LoginItemManager(service: service).applyFirstLaunchDefault(defaults: defaults)
            XCTAssertEqual(service.registerCalls, 1)
            XCTAssertEqual(service.status, .notRegistered)
        }
    }

    func testFirstLaunchRequestsRegistrationWhenMainAppHasNoRecord() throws {
        try withFreshDefaults { defaults in
            let service = FakeLoginItemService()
            service.status = .notFound
            let manager = LoginItemManager(service: service)
            manager.applyFirstLaunchDefault(defaults: defaults)
            XCTAssertEqual(service.registerCalls, 1)
            XCTAssertTrue(manager.isEnabled)
        }
    }

    func testFirstLaunchRespectsExistingSystemStatusAndChangesInSystemSettings() throws {
        for status: SMAppService.Status in [.enabled, .requiresApproval] {
            try withFreshDefaults { defaults in
                let service = FakeLoginItemService()
                service.status = status
                let manager = LoginItemManager(service: service)
                manager.applyFirstLaunchDefault(defaults: defaults)
                XCTAssertEqual(service.registerCalls, 0)
                XCTAssertEqual(manager.isEnabled, status == .enabled)
                XCTAssertEqual(manager.requiresApproval, status == .requiresApproval)

                service.status = .notRegistered
                LoginItemManager(service: service).applyFirstLaunchDefault(defaults: defaults)
                XCTAssertEqual(service.registerCalls, 0)
            }
        }
    }

    func testFailedDefaultRegistrationCanStillBeEnabledManually() throws {
        try withFreshDefaults { defaults in
            let service = FakeLoginItemService()
            service.errorToThrow = StubError()
            let manager = LoginItemManager(service: service)
            manager.applyFirstLaunchDefault(defaults: defaults)
            XCTAssertFalse(manager.isEnabled)
            XCTAssertNotNil(manager.lastErrorDescription)

            service.errorToThrow = nil
            manager.applyFirstLaunchDefault(defaults: defaults)
            XCTAssertEqual(service.registerCalls, 1)
            manager.setEnabled(true)
            XCTAssertEqual(service.registerCalls, 2)
            XCTAssertTrue(manager.isEnabled)
        }
    }

    func testRefreshReflectsCurrentStatus() {
        let service = FakeLoginItemService()
        service.status = .enabled

        let manager = LoginItemManager(service: service)
        manager.refresh()

        XCTAssertTrue(manager.isEnabled)
        XCTAssertFalse(manager.requiresApproval)
    }

    func testEnablingRegistersAndRefreshes() {
        let service = FakeLoginItemService()
        let manager = LoginItemManager(service: service)

        manager.setEnabled(true)

        XCTAssertEqual(service.registerCalls, 1)
        XCTAssertTrue(manager.isEnabled)
        XCTAssertNil(manager.lastErrorDescription)
    }

    func testDisablingUnregistersAndRefreshes() {
        let service = FakeLoginItemService()
        service.status = .enabled
        let manager = LoginItemManager(service: service)
        manager.refresh()

        manager.setEnabled(false)

        XCTAssertEqual(service.unregisterCalls, 1)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertNil(manager.lastErrorDescription)
    }

    func testRedundantToggleDoesNotCallService() {
        let service = FakeLoginItemService()
        service.status = .enabled
        let manager = LoginItemManager(service: service)
        manager.refresh()

        manager.setEnabled(true)

        XCTAssertEqual(service.registerCalls, 0)
        XCTAssertEqual(service.unregisterCalls, 0)
    }

    func testRequiresApprovalIsNotReportedAsEnabled() {
        let service = FakeLoginItemService()
        service.status = .requiresApproval
        let manager = LoginItemManager(service: service)
        manager.refresh()

        XCTAssertFalse(manager.isEnabled)
        XCTAssertTrue(manager.requiresApproval)

        manager.setEnabled(true)
        XCTAssertEqual(service.registerCalls, 1)
    }

    func testRefreshClearsStaleError() {
        let service = FakeLoginItemService()
        service.errorToThrow = StubError()
        let manager = LoginItemManager(service: service)

        manager.setEnabled(true)
        XCTAssertEqual(manager.lastErrorDescription, "registration denied")

        service.errorToThrow = nil
        service.status = .enabled
        manager.refresh()

        XCTAssertNil(manager.lastErrorDescription)
        XCTAssertTrue(manager.isEnabled)
    }

    func testRegistrationFailureIsSurfacedAndStateRefreshed() {
        let service = FakeLoginItemService()
        service.errorToThrow = StubError()
        let manager = LoginItemManager(service: service)

        manager.setEnabled(true)

        XCTAssertEqual(manager.lastErrorDescription, "registration denied")
        XCTAssertFalse(manager.isEnabled)

        service.errorToThrow = nil
        manager.setEnabled(true)

        XCTAssertTrue(manager.isEnabled)
        XCTAssertNil(manager.lastErrorDescription)
    }
}
