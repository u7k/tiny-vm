// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit

extension Notification.Name {
    static let menuBarHidingDidChange = Notification.Name("AppleInterfaceMenuBarHidingChangedNotification")
}

struct MenuBarHideHold: Codable, Equatable {
    var previous: Bool?
    var temporarilyVisible: Bool?

    var applied: Bool {
        temporarilyVisible != true
    }
}

@MainActor
final class MenuBarAutohideHold {
    struct System {
        let preference: @MainActor () -> Bool?
        let apply: @MainActor (Bool?) -> Bool

        static var live: System {
            System(
                preference: {
                    CFPreferencesCopyValue(
                        hideKey as CFString,
                        kCFPreferencesAnyApplication,
                        kCFPreferencesCurrentUser,
                        kCFPreferencesAnyHost
                    ) as? Bool
                },
                apply: { value in
                    CFPreferencesSetValue(
                        hideKey as CFString,
                        value.map { $0 as CFBoolean },
                        kCFPreferencesAnyApplication,
                        kCFPreferencesCurrentUser,
                        kCFPreferencesAnyHost
                    )
                    guard CFPreferencesSynchronize(
                        kCFPreferencesAnyApplication,
                        kCFPreferencesCurrentUser,
                        kCFPreferencesAnyHost
                    ), SkyLight.shared.setMenuBarAutohideEnabled(value == true) else { return false }
                    DistributedNotificationCenter.default().postNotificationName(
                        .menuBarHidingDidChange,
                        object: nil,
                        userInfo: nil,
                        deliverImmediately: true
                    )
                    return true
                }
            )
        }

        private static let hideKey = "_HIHideMenuBar"
    }

    private let system: System
    private let runtimeState: RuntimeStateStore
    private var menuAccess = false

    init(system: System = .live, runtimeState: RuntimeStateStore) {
        self.system = system
        self.runtimeState = runtimeState
        if runtimeState.menuBarHideHold != nil {
            restorePreference()
        }
    }

    @discardableResult
    func setMenuAccess(_ active: Bool) -> Bool {
        guard menuAccess != active else { return true }
        if active {
            let current = system.preference()
            let previousHold = currentHold(matching: current)
            var hold = previousHold ?? MenuBarHideHold(previous: current)
            hold.temporarilyVisible = true
            saveHold(hold)
            guard system.apply(false) else {
                Log.hiddenBar.error("Failed to reveal the macOS menu bar for menu access")
                if system.preference() == false {
                    restorePreference()
                } else {
                    saveHold(previousHold)
                }
                return false
            }
            menuAccess = true
            return true
        }
        menuAccess = false
        return restorePreference()
    }

    private func currentHold(matching preference: Bool?) -> MenuBarHideHold? {
        guard let hold = runtimeState.menuBarHideHold, preference == hold.applied else { return nil }
        return hold
    }

    private func saveHold(_ hold: MenuBarHideHold?) {
        runtimeState.menuBarHideHold = hold
        runtimeState.flushNow()
    }

    @discardableResult
    private func restorePreference() -> Bool {
        let current = system.preference()
        let target: Bool?
        if let hold = currentHold(matching: current) {
            target = hold.previous
        } else {
            target = current
        }
        guard system.apply(target) else {
            Log.hiddenBar.error("Failed to restore the macOS menu bar setting")
            return false
        }
        saveHold(nil)
        return true
    }
}

extension WorkspaceBarManager {
    static func coversAppMenus(_ resolved: ResolvedBarSettings) -> Bool {
        resolved.notchMode == .fillLeftOfNotch
    }
}

extension SkyLight {
    func setMenuBarAutohideEnabled(_ enabled: Bool) -> Bool {
        spaces.setMenuBarAutohideEnabled?(getMainConnectionID(), enabled) == .success
    }
}
