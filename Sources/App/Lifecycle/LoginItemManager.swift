// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import Foundation
import Observation
import OSLog
import ServiceManagement

@MainActor
protocol LoginItemService: AnyObject {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItemService {}

@MainActor
@Observable
final class LoginItemManager {
    private static let logger = Logger(subsystem: "com.uygurk.tinyvm", category: "LoginItem")
    private let service: any LoginItemService

    private(set) var isEnabled = false
    private(set) var requiresApproval = false
    private(set) var lastErrorDescription: String?

    init(service: any LoginItemService = SMAppService.mainApp) {
        self.service = service
    }

    func applyFirstLaunchDefault(defaults: UserDefaults) {
        let key = "hasAppliedStartAtLoginDefault"
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        let status = service.status
        Self.logger.info("First launch login item status: \(status.rawValue)")
        switch status {
        case .notRegistered, .notFound:
            setEnabled(true)
        default:
            updateStatus()
        }
    }

    func refresh() {
        lastErrorDescription = nil
        updateStatus()
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
            lastErrorDescription = nil
        } catch {
            lastErrorDescription = error.localizedDescription
            let failure = error as NSError
            Self.logger.error("Login item update failed (enabled: \(enabled), domain: \(failure.domain, privacy: .public), code: \(failure.code))")
        }
        updateStatus()
    }

    private func updateStatus() {
        let status = service.status
        isEnabled = status == .enabled
        requiresApproval = status == .requiresApproval
    }

    static func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
