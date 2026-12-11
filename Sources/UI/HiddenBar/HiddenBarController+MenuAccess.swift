// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit

extension HiddenBarController {
    static func live(
        settings: SettingsStore,
        menuBarHold: MenuBarAutohideHold,
        stateDirectory: URL
    ) -> HiddenBarController {
        HiddenBarController(
            settings: settings,
            hider: .live(in: stateDirectory),
            setMenuAccess: { menuBarHold.setMenuAccess($0) }
        )
    }

    func takeMenuAccessForReveal() -> Bool {
        if !holdsMenuAccess {
            holdsMenuAccess = setMenuAccess(true)
        }
        return holdsMenuAccess
    }

    func resolveRevealedItems(
        for bundleID: String,
        owner: HiddenBarActivationOwner
    ) async -> [ResolvedMenuBarItem]? {
        let snapshot = HiddenBarRunningAppsSnapshot.current()
        let candidates = snapshot.candidates.filter { $0.bundleID == bundleID && $0.pid == owner.pid }
        guard !candidates.isEmpty else { return nil }
        let resolution = await itemService.resolveItems(
            candidates: candidates,
            bundleIDs: [bundleID],
            allowEmptyBundleIDs: owner.allowsAuthoritativeEmpty ? [bundleID] : []
        )
        guard !Task.isCancelled, temporarilyRevealed.contains(bundleID),
              let items = resolution.itemsByBundleID[bundleID]
        else { return nil }
        return items
    }
}
