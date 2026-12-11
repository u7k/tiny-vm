// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import Foundation

struct NiriAxisSolveKey: Equatable {
    let containerRevision: UInt64
    let configurationRevision: UInt64
    let availableSpace: CGFloat
    let gap: CGFloat
    let isTabbed: Bool
    let isVertical: Bool
}
