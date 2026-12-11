// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import SwiftUI

extension CommandPaletteView {
    var launcherResults: some View {
        CommandPaletteLauncherResultsView(
            mode: controller.selectedMode,
            applicationSections: controller.displayedApplicationSections,
            fileSections: controller.fileSections,
            chips: controller.launcherChips,
            selectedChipID: controller.selectedLauncherChipID,
            viewStyle: controller.launcherViewStyle,
            selectedItem: controller.selectedLauncherItem,
            scrollRequest: controller.selectionScrollRequest,
            requestGeneration: controller.launcherRequestGeneration,
            showsPaths: controller.launcherShowsPaths,
            onChipSelect: { controller.selectLauncherChip($0) },
            onViewStyleChange: { controller.setLauncherViewStyle($0) },
            onSelect: { controller.selectLauncherItem($0, activate: false) },
            onActivate: { controller.selectLauncherItem($0, activate: true) },
            onContextAction: { controller.performLauncherContextAction($1, for: $0) },
            onColumnCountChange: { controller.launcherColumnCount = $0 },
            filter: controller.launcherFilter,
            savedEntries: controller.selectedMode == .applications ? controller.launcherSavedEntries : [],
            executables: controller.launcherExecutables,
            cliLoading: controller.launcherFilter == .cli && LauncherExecutableCatalog.shared.isLoading,
            cliFailure: controller.launcherFilter == .cli ? LauncherExecutableCatalog.shared.failure : nil,
            onFilter: controller.selectLauncherFilter,
            onAdd: controller.addLauncherEntry,
            onManage: { controller.showLauncherSettings() },
            onRefresh: controller.refreshLauncher
        )
    }
}
