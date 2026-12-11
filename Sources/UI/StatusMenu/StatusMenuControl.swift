// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit
import Observation
import SwiftUI

enum StatusMenuControlPreview: Equatable {
    case focusedWindow
    case workspaceBar
    case keepAwake
    case focusMouse
    case focusEdge
    case mouseToFocused
    case followMonitor
    case moveEdge
    case mouseWarp
    case hiddenMenuIcons
}

enum StatusMenuControl: String, CaseIterable, Identifiable {
    case bordersEnabled
    case workspaceBarEnabled
    case preventSleepEnabled
    case focusFollowsMouse
    case focusCrossesMonitorAtEdge
    case moveMouseToFocusedWindow
    case focusFollowsWindowToMonitor
    case moveCrossesMonitorAtEdge
    case mouseWarpEnabled
    case hiddenBarEnabled

    var id: String {
        rawValue
    }

    var icon: String {
        switch self {
        case .bordersEnabled:
            "square.dashed"
        case .workspaceBarEnabled:
            "menubar.rectangle"
        case .preventSleepEnabled:
            "moon.zzz"
        case .focusFollowsMouse:
            "cursorarrow.motionlines"
        case .focusCrossesMonitorAtEdge:
            "display.2"
        case .moveMouseToFocusedWindow:
            "arrow.up.left.and.down.right.magnifyingglass"
        case .focusFollowsWindowToMonitor:
            "arrow.right.square"
        case .moveCrossesMonitorAtEdge:
            "macwindow.on.rectangle"
        case .mouseWarpEnabled:
            "arrow.left.arrow.right"
        case .hiddenBarEnabled:
            "eye.slash"
        }
    }

    var label: String {
        switch self {
        case .bordersEnabled:
            String(localized: "Borders")
        case .workspaceBarEnabled:
            String(localized: "Workspace Bar")
        case .preventSleepEnabled:
            String(localized: "Keep Awake")
        case .focusFollowsMouse:
            String(localized: "Focus Mouse")
        case .focusCrossesMonitorAtEdge:
            String(localized: "Focus Edge")
        case .moveMouseToFocusedWindow:
            String(localized: "Mouse to Focused")
        case .focusFollowsWindowToMonitor:
            String(localized: "Follow Monitor")
        case .moveCrossesMonitorAtEdge:
            String(localized: "Move Edge")
        case .mouseWarpEnabled:
            String(localized: "Mouse Warp")
        case .hiddenBarEnabled:
            String(localized: "Hide Menu Icons")
        }
    }

    var accessibilityName: String {
        switch self {
        case .bordersEnabled:
            String(localized: "Window Borders")
        case .workspaceBarEnabled:
            String(localized: "Workspace Bar")
        case .preventSleepEnabled:
            String(localized: "Keep Awake")
        case .focusFollowsMouse:
            String(localized: "Focus Follows Mouse")
        case .focusCrossesMonitorAtEdge:
            String(localized: "Focus Across Monitor at Edge")
        case .moveMouseToFocusedWindow:
            String(localized: "Mouse to Focused")
        case .focusFollowsWindowToMonitor:
            String(localized: "Follow Window to Monitor")
        case .moveCrossesMonitorAtEdge:
            String(localized: "Move Window Across Monitor at Edge")
        case .mouseWarpEnabled:
            String(localized: "Mouse Warp")
        case .hiddenBarEnabled:
            String(localized: "Hide Menu Bar Icons")
        }
    }

    var explanation: String {
        String(localized: explanationResource)
    }

    private var explanationResource: LocalizedStringResource {
        switch self {
        case .bordersEnabled:
            "Draw an outline around the focused window."
        case .workspaceBarEnabled:
            "Show a clickable workspace bar on each display."
        case .preventSleepEnabled:
            "Keep the display awake while you are signed in and active."
        case .focusFollowsMouse:
            "Focus a window when the pointer enters it."
        case .focusCrossesMonitorAtEdge:
            "Continue to the adjacent display when navigating past the last window."
        case .moveMouseToFocusedWindow:
            "Move the pointer into the window you focus with a navigation command."
        case .focusFollowsWindowToMonitor:
            "Switch to the destination workspace when you send a window or column there."
        case .moveCrossesMonitorAtEdge:
            "Move a window to the adjacent display when it reaches a workspace edge."
        case .mouseWarpEnabled:
            "Move the pointer between matching edges in your display arrangement."
        case .hiddenBarEnabled:
            "Hides the menu-bar items selected in Settings. Right-click or Option-click tinyvm’s icon to reveal the hidden-icons bar."
        }
    }

    var preview: StatusMenuControlPreview {
        switch self {
        case .bordersEnabled:
            .focusedWindow
        case .workspaceBarEnabled:
            .workspaceBar
        case .preventSleepEnabled:
            .keepAwake
        case .focusFollowsMouse:
            .focusMouse
        case .focusCrossesMonitorAtEdge:
            .focusEdge
        case .moveMouseToFocusedWindow:
            .mouseToFocused
        case .focusFollowsWindowToMonitor:
            .followMonitor
        case .moveCrossesMonitorAtEdge:
            .moveEdge
        case .mouseWarpEnabled:
            .mouseWarp
        case .hiddenBarEnabled:
            .hiddenMenuIcons
        }
    }
}

struct ToggleTileSpec: Identifiable {
    let control: StatusMenuControl
    let isOn: Binding<Bool>

    var id: String {
        control.id
    }
}
