// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit
import Combine
@testable import OmniWM
import XCTest

@MainActor
final class CommandPaletteFocusTests: XCTestCase {
    func testAnimatedPaletteRevealsCompactAndExpandsWhileSearchStaysFocused() async throws {
        let fixture = CommandPaletteFocusFixture(animationsEnabled: true)
        defer { fixture.cleanup() }
        let panel = try await showAndWaitForEditing(fixture)
        let compactFrame = panel.frame

        XCTAssertTrue(fixture.palette.isVisible)
        XCTAssertTrue(panel.isVisible)
        XCTAssertFalse(fixture.palette.isExpanded)
        XCTAssertLessThan(compactFrame.height, 100)

        let revealed = expectation(description: "Compact palette completes its reveal")
        let revealObservation = panel.publisher(for: \.alphaValue, options: [.initial, .new])
            .first { $0 >= 0.99 }
            .sink { _ in revealed.fulfill() }
        await fulfillment(of: [revealed], timeout: failureBound)
        revealObservation.cancel()
        XCTAssertEqual(panel.frame.height, compactFrame.height)

        let expanded = expectation(description: "Animated panel reaches expanded height")
        let resizeEvents = NotificationCenter.default.publisher(for: NSWindow.didResizeNotification, object: panel)
            .compactMap { ($0.object as? NSPanel)?.frame.height }
            .share()
        let expandedObservation = resizeEvents
            .first { $0 >= CommandPalettePanel.expandedHeight - 0.5 }
            .sink { _ in expanded.fulfill() }

        try fixture.insertText("first")
        XCTAssertTrue(fixture.palette.isExpanded)
        XCTAssertEqual(panel.frame.height, compactFrame.height)
        await fulfillment(of: [expanded], timeout: failureBound)
        expandedObservation.cancel()
        fixture.layout()
        XCTAssertTrue(fixture.palette.isExpanded)
        XCTAssertEqual(panel.frame.height, CommandPalettePanel.expandedHeight)
        XCTAssertTrue(panel.firstResponder is NSTextView)
        try fixture.insertText(" second")
        XCTAssertEqual(fixture.palette.searchText, "first second")

        let closing = expectation(description: "Cancel animation starts collapsing the panel")
        let closingObservation = resizeEvents
            .first { $0 < CommandPalettePanel.expandedHeight - 0.5 }
            .sink { _ in closing.fulfill() }
        fixture.palette.toggle(wmController: fixture.controller)
        XCTAssertFalse(fixture.palette.isVisible)
        XCTAssertEqual(panel.frame.height, CommandPalettePanel.expandedHeight)
        XCTAssertEqual(fixture.palette.searchText, "first second")
        await fulfillment(of: [closing], timeout: failureBound)
        closingObservation.cancel()
        XCTAssertEqual(fixture.palette.searchText, "first second")

        let reopenedPanel = try await showAndWaitForEditing(fixture)
        XCTAssertTrue(reopenedPanel === panel)
        let reopenedExpansion = expectation(description: "Reopened palette reaches expanded height")
        let reopenedObservation = resizeEvents
            .first { $0 >= CommandPalettePanel.expandedHeight - 0.5 }
            .sink { _ in reopenedExpansion.fulfill() }
        try fixture.insertText("reopened")
        await fulfillment(of: [reopenedExpansion], timeout: failureBound)
        reopenedObservation.cancel()
        XCTAssertTrue(panel.isVisible)
        XCTAssertTrue(fixture.palette.isVisible)
        XCTAssertTrue(fixture.palette.isExpanded)
        XCTAssertEqual(fixture.palette.searchText, "reopened")
        XCTAssertTrue(panel.firstResponder is NSTextView)
    }

    func testCollapsedDownAndEnterExpandWindowsWithoutSkippingFirstRow() throws {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let manager = fixture.controller.workspaceManager
        let workspaceId = try XCTUnwrap(manager.workspaceId(for: "1", createIfMissing: true))
        for windowId in [92_201, 92_202] {
            _ = manager.addWindow(
                AXWindowRef(element: AXUIElementCreateApplication(92_200), windowId: windowId),
                pid: 92_200,
                windowId: windowId,
                to: workspaceId
            )
        }
        _ = try fixture.show()
        let first = try XCTUnwrap(fixture.palette.filteredWindowItems.first?.id)
        let second = try XCTUnwrap(fixture.palette.filteredWindowItems.dropFirst().first?.id)
        XCTAssertFalse(fixture.palette.isExpanded)
        XCTAssertEqual(fixture.palette.selectedItemID, .window(first))

        fixture.palette.moveSelection(by: 1)
        XCTAssertTrue(fixture.palette.isExpanded)
        XCTAssertEqual(fixture.palette.selectedItemID, .window(first))
        fixture.palette.moveSelection(by: 1)
        XCTAssertEqual(fixture.palette.selectedItemID, .window(second))

        fixture.palette.toggle(wmController: fixture.controller)
        _ = try fixture.show()
        XCTAssertFalse(fixture.palette.isExpanded)
        fixture.palette.selectCurrent()
        XCTAssertTrue(fixture.palette.isExpanded)
        XCTAssertEqual(fixture.palette.selectedItemID, .window(first))
    }

    func testTypingExpandsCompactPaletteAndKeepsSearchEditable() async throws {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let panel = try await showAndWaitForEditing(fixture)
        let compactFrame = panel.frame

        XCTAssertFalse(fixture.palette.isExpanded)
        XCTAssertLessThan(compactFrame.height, 100)

        try fixture.insertText("first")
        fixture.layout()

        XCTAssertTrue(fixture.palette.isExpanded)
        XCTAssertGreaterThan(panel.frame.height, compactFrame.height + 200)
        XCTAssertEqual(panel.frame.maxY, compactFrame.maxY)
        try fixture.insertText(" second")
        XCTAssertEqual(fixture.palette.searchText, "first second")
    }

    func testModeSelectionExpandsCompactPaletteAndKeepsSearchEditable() async throws {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let panel = try await showAndWaitForEditing(fixture)
        let compactFrame = panel.frame

        fixture.palette.selectMode(.commands)
        fixture.layout()

        XCTAssertEqual(fixture.palette.selectedMode, .commands)
        XCTAssertTrue(fixture.palette.isExpanded)
        XCTAssertGreaterThan(panel.frame.height, compactFrame.height + 200)
        XCTAssertEqual(panel.frame.maxY, compactFrame.maxY)
        try fixture.insertText("query")
        XCTAssertEqual(fixture.palette.searchText, "query")
    }

    func testResizedExpandedPaletteKeepsPlacementAcrossReopen() async throws {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let panel = try await showAndWaitForEditing(fixture)

        fixture.palette.selectMode(.commands)
        fixture.layout()
        let initialFrame = panel.frame
        let requestedFrame = panel.constrainFrameRect(
            NSRect(
                x: initialFrame.minX + 24,
                y: initialFrame.minY + 20,
                width: initialFrame.width + 40,
                height: initialFrame.height + 32
            ),
            to: try XCTUnwrap(panel.screen)
        )
        panel.setFrame(requestedFrame, display: true)
        fixture.layout()
        let resizedFrame = panel.frame

        XCTAssertGreaterThan(resizedFrame.width, initialFrame.width + 20)
        XCTAssertGreaterThan(resizedFrame.height, initialFrame.height + 16)
        XCTAssertEqual(resizedFrame.minX, requestedFrame.minX)
        XCTAssertEqual(resizedFrame.minY, requestedFrame.minY)

        fixture.palette.toggle(wmController: fixture.controller)
        XCTAssertFalse(panel.isVisible)

        let reopenedPanel = try await showAndWaitForEditing(fixture)
        XCTAssertTrue(reopenedPanel === panel)
        XCTAssertFalse(fixture.palette.isExpanded)
        XCTAssertEqual(reopenedPanel.frame.minX, resizedFrame.minX)
        XCTAssertEqual(reopenedPanel.frame.width, resizedFrame.width)
        XCTAssertEqual(reopenedPanel.frame.maxY, resizedFrame.maxY)

        fixture.palette.selectMode(.commands)
        fixture.layout()
        XCTAssertTrue(fixture.palette.isExpanded)
        XCTAssertEqual(reopenedPanel.frame.minX, resizedFrame.minX)
        XCTAssertEqual(reopenedPanel.frame.width, resizedFrame.width)
        XCTAssertEqual(reopenedPanel.frame.height, resizedFrame.height)
        XCTAssertEqual(reopenedPanel.frame.maxY, resizedFrame.maxY)
    }

    func testOpeningAndReopeningFocusSearchWithoutClicking() async throws {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let panel = try await showAndWaitForEditing(fixture)

        try fixture.insertText("first")
        XCTAssertEqual(fixture.palette.searchText, "first")

        fixture.palette.toggle(wmController: fixture.controller)
        fixture.layout()
        XCTAssertFalse(fixture.palette.isVisible)
        XCTAssertFalse(panel.isVisible)

        let reopenedPanel = try await showAndWaitForEditing(fixture)
        XCTAssertTrue(reopenedPanel === panel)
        XCTAssertEqual(fixture.palette.searchText, "")
        try fixture.insertText("second")
        XCTAssertEqual(fixture.palette.searchText, "second")
    }

    func testPalettePanelIsNonactivatingAndSearchRemainsFocused() async throws {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard session?["CGSSessionScreenIsLocked"] as? Bool != true else {
            throw MissingTestPrerequisite("A locked console cannot grant key-window status")
        }
        _ = NSApplication.shared
        let originalPolicy = NSApp.activationPolicy()
        NSApp.setActivationPolicy(.accessory)
        defer { NSApp.setActivationPolicy(originalPolicy) }
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let panel = try await showAndWaitForEditing(fixture)

        XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
        XCTAssertTrue(
            panel.isKeyWindow,
            "active=\(NSApp.isActive) visible=\(panel.isVisible) key=\(String(describing: NSApp.keyWindow))"
        )
        try fixture.insertText("search")
        XCTAssertEqual(fixture.palette.searchText, "search")
    }

    func testChangingModeReturnsFocusToSearch() async throws {
        let app = NSRunningApplication.current
        let fixture = CommandPaletteFocusFixture { environment in
            environment.frontmostApplication = { app }
            environment.runningApplication = { pid in pid == app.processIdentifier ? app : nil }
            environment.ownBundleIdentifier = { "org.example.palette-test" }
            environment.fetchMenuItems = { _ in [] }
        }
        defer { fixture.cleanup() }
        let panel = try await showAndWaitForEditing(fixture)
        for mode in [CommandPaletteMode.commands, .windows, .menu] {
            XCTAssertTrue(panel.makeFirstResponder(nil))
            fixture.palette.selectedMode = mode
            fixture.layout()
            try fixture.insertText(mode.rawValue)
            XCTAssertTrue(fixture.palette.searchText.hasSuffix(mode.rawValue))
            XCTAssertEqual(fixture.palette.selectedMode, mode)
        }
    }

    func testRequestedModeOpensSwitchesAndClosesPalette() throws {
        let fixture = CommandPaletteFocusFixture(initialMode: .commands)
        defer { fixture.cleanup() }

        _ = try fixture.show(mode: .windows)
        XCTAssertTrue(fixture.palette.isVisible)
        XCTAssertEqual(fixture.palette.selectedMode, .windows)
        XCTAssertEqual(fixture.controller.settings.commandPaletteLastMode, .windows)

        fixture.palette.searchText = "query"
        fixture.palette.toggle(wmController: fixture.controller, mode: .commands)
        XCTAssertTrue(fixture.palette.isVisible)
        XCTAssertEqual(fixture.palette.selectedMode, .commands)
        XCTAssertEqual(fixture.palette.searchText, "query")

        fixture.palette.toggle(wmController: fixture.controller, mode: .commands)
        XCTAssertFalse(fixture.palette.isVisible)

        fixture.palette.toggle(wmController: fixture.controller)
        XCTAssertTrue(fixture.palette.isVisible)
        XCTAssertEqual(fixture.palette.selectedMode, .commands)
    }

    func testCommandSelectionRunsThroughDispatcherAndDismisses() throws {
        var dispatched: [HotkeyCommand] = []
        let fixture = CommandPaletteFocusFixture { environment in
            environment.performCommand = { _, command in
                dispatched.append(command)
                return .executed
            }
        }
        defer { fixture.cleanup() }
        _ = try fixture.show()

        fixture.palette.selectMode(.commands)
        fixture.palette.selectedItemID = .command("openMenuAnywhere")
        fixture.palette.selectCurrent()

        XCTAssertEqual(dispatched, [.openMenuAnywhere])
        XCTAssertFalse(fixture.palette.isVisible)
    }

    func testCommandForInactiveLayoutCannotBeSelected() throws {
        var dispatched: [HotkeyCommand] = []
        let fixture = CommandPaletteFocusFixture { environment in
            environment.performCommand = { _, command in
                dispatched.append(command)
                return .executed
            }
        }
        defer { fixture.cleanup() }
        _ = try fixture.show()
        let incompatible = try XCTUnwrap(fixture.palette.commandItems.first { !$0.isLayoutCompatible })

        fixture.palette.selectMode(.commands)
        fixture.palette.selectedItemID = .command(incompatible.id)
        fixture.palette.selectCurrent()

        XCTAssertTrue(dispatched.isEmpty)
        XCTAssertTrue(fixture.palette.isVisible)
    }

    func testCommandWaitsForCapturedAppAndWindowFocus() {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let app = NSRunningApplication.current
        var frontmostApp: NSRunningApplication?
        var focusedWindowID: CGWindowID = 43
        var dispatched: [HotkeyCommand] = []
        var environment = CommandPaletteEnvironment()
        environment.ownProcessIdentifier = { -1 }
        environment.runningApplication = { pid in pid == app.processIdentifier ? app : nil }
        environment.frontmostApplication = { frontmostApp }
        environment.restoreCommandFocus = { _ in true }
        environment.focusedWindowID = { _ in focusedWindowID }
        environment.performCommand = { _, command in
            dispatched.append(command)
            return .executed
        }
        let focusSession = CommandPaletteFocusSession(environment: environment)
        let executor = CommandPaletteActionExecutor(environment: environment, focusSession: focusSession)
        let target = CommandPaletteFocusTarget(app: .init(app: app), focusedWindow: nil, focusedWindowID: 42)

        executor.perform(.command(fixture.controller, .openMenuAnywhere, target))
        XCTAssertTrue(dispatched.isEmpty)
        frontmostApp = app
        executor.applicationActivated(pid: app.processIdentifier)
        XCTAssertTrue(dispatched.isEmpty)
        focusedWindowID = 42
        executor.focusedWindowChanged(pid: app.processIdentifier)
        executor.focusedWindowChanged(pid: app.processIdentifier)
        XCTAssertEqual(dispatched, [.openMenuAnywhere])
    }

    func testCancelledCommandHandoffDoesNotDispatch() {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let app = NSRunningApplication.current
        var frontmostApp: NSRunningApplication?
        var dispatched: [HotkeyCommand] = []
        var presentedMessages: [String] = []
        var environment = CommandPaletteEnvironment()
        environment.ownProcessIdentifier = { -1 }
        environment.runningApplication = { pid in pid == app.processIdentifier ? app : nil }
        environment.frontmostApplication = { frontmostApp }
        environment.restoreCommandFocus = { _ in true }
        environment.performCommand = { _, command in
            dispatched.append(command)
            return .executed
        }
        environment.presentCommandFailure = { presentedMessages.append($0) }
        let focusSession = CommandPaletteFocusSession(environment: environment)
        let executor = CommandPaletteActionExecutor(environment: environment, focusSession: focusSession)
        let target = CommandPaletteFocusTarget(app: .init(app: app), focusedWindow: nil, focusedWindowID: nil)

        executor.perform(.command(fixture.controller, .openMenuAnywhere, target))
        executor.cancelPendingCommand()
        frontmostApp = app
        executor.applicationActivated(pid: app.processIdentifier)
        XCTAssertTrue(dispatched.isEmpty)
        XCTAssertTrue(presentedMessages.isEmpty)
    }

    func testUnrelatedActivationCancelsCommandHandoff() {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let app = NSRunningApplication.current
        var frontmostApp: NSRunningApplication?
        var dispatched: [HotkeyCommand] = []
        var presentedMessages: [String] = []
        var environment = CommandPaletteEnvironment()
        environment.ownProcessIdentifier = { -1 }
        environment.runningApplication = { pid in pid == app.processIdentifier ? app : nil }
        environment.frontmostApplication = { frontmostApp }
        environment.restoreCommandFocus = { _ in true }
        environment.performCommand = { _, command in
            dispatched.append(command)
            return .executed
        }
        environment.presentCommandFailure = { presentedMessages.append($0) }
        let focusSession = CommandPaletteFocusSession(environment: environment)
        let executor = CommandPaletteActionExecutor(environment: environment, focusSession: focusSession)
        let target = CommandPaletteFocusTarget(app: .init(app: app), focusedWindow: nil, focusedWindowID: nil)

        executor.perform(.command(fixture.controller, .openMenuAnywhere, target))
        executor.applicationActivated(pid: app.processIdentifier + 1)
        frontmostApp = app
        executor.applicationActivated(pid: app.processIdentifier)
        XCTAssertTrue(dispatched.isEmpty)
        XCTAssertEqual(presentedMessages, ["Focus moved to another app."])
    }

    func testUnavailableCommandTargetReportsFailureWithoutRetargeting() {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        let app = NSRunningApplication.current
        var dispatched = false
        var presentedMessages: [String] = []
        var environment = CommandPaletteEnvironment()
        environment.ownProcessIdentifier = { -1 }
        environment.runningApplication = { _ in nil }
        environment.performCommand = { _, _ in
            dispatched = true
            return .executed
        }
        environment.presentCommandFailure = { presentedMessages.append($0) }
        let focusSession = CommandPaletteFocusSession(environment: environment)
        let executor = CommandPaletteActionExecutor(environment: environment, focusSession: focusSession)
        let target = CommandPaletteFocusTarget(app: .init(app: app), focusedWindow: nil, focusedWindowID: nil)

        executor.perform(.command(fixture.controller, .openMenuAnywhere, target))

        XCTAssertFalse(dispatched)
        XCTAssertEqual(presentedMessages, ["The original app is no longer available."])
    }

    func testCommandDispatcherFailureIsReported() {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        var presentedMessages: [String] = []
        var environment = CommandPaletteEnvironment()
        environment.performCommand = { _, _ in .windowActionFailed }
        environment.presentCommandFailure = { presentedMessages.append($0) }
        let focusSession = CommandPaletteFocusSession(environment: environment)
        let executor = CommandPaletteActionExecutor(environment: environment, focusSession: focusSession)

        executor.perform(.command(fixture.controller, .windowState(.close), nil))

        XCTAssertEqual(presentedMessages, ["The command could not be completed."])
    }

    func testCommandNoChangeDoesNotPresentFailure() {
        let fixture = CommandPaletteFocusFixture()
        defer { fixture.cleanup() }
        var presentedMessages: [String] = []
        var environment = CommandPaletteEnvironment()
        environment.performCommand = { _, _ in .noChange }
        environment.presentCommandFailure = { presentedMessages.append($0) }
        let focusSession = CommandPaletteFocusSession(environment: environment)
        let executor = CommandPaletteActionExecutor(environment: environment, focusSession: focusSession)

        executor.perform(.command(fixture.controller, .openMenuAnywhere, nil))

        XCTAssertTrue(presentedMessages.isEmpty)
    }

    private func showAndWaitForEditing(_ fixture: CommandPaletteFocusFixture) async throws -> NSPanel {
        let panel = try fixture.show()
        let editing = expectation(description: "Search becomes the first responder")
        let observation = panel.publisher(for: \.firstResponder, options: [.initial, .new])
            .first { $0 is NSTextView }
            .sink { _ in editing.fulfill() }
        await fulfillment(of: [editing], timeout: failureBound)
        observation.cancel()
        return panel
    }

    private func sendKey(keyCode: UInt16, characters: String, to panel: NSPanel) throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: panel.windowNumber,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: keyCode
        ))
        NSApp.sendEvent(event)
    }
}

@MainActor
final class CommandPaletteFocusFixture {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("OmniWMPaletteFocusTests-\(UUID())")
    let controller: WMController
    let palette: CommandPaletteController
    let registry = OwnedWindowRegistry(surfaceCoordinator: SurfaceCoordinator())
    private(set) var panel: NSPanel?

    init(
        initialMode: CommandPaletteMode = .windows,
        animationsEnabled: Bool = false,
        configureEnvironment: ((inout CommandPaletteEnvironment) -> Void)? = nil
    ) {
        _ = NSApplication.shared
        let settings = SettingsStore(
            persistence: SettingsFilePersistence(
                directory: root.appendingPathComponent("config"),
                startWatching: false,
                deferSaves: false
            ),
            runtimeState: RuntimeStateStore(directory: root.appendingPathComponent("state"), deferSaves: false),
            autosaveEnabled: false
        )
        settings.commandPaletteLastMode = initialMode
        controller = WMController(
            settings: settings,
            diagnosticsDirectory: root.appendingPathComponent("diagnostics"),
            windowFocusOperations: WindowFocusOperations(
                activateApp: { _ in },
                focusSpecificWindow: { _, _, _ in },
                raiseWindow: { _ in }
            )
        )
        var environment = CommandPaletteEnvironment()
        environment.frontmostApplication = { nil }
        environment.runningApplication = { _ in nil }
        configureEnvironment?(&environment)
        palette = CommandPaletteController(
            motionPolicy: MotionPolicy(animationsEnabled: animationsEnabled),
            environment: environment,
            ownedWindowRegistry: registry
        )
    }

    func show(mode: CommandPaletteMode? = nil) throws -> NSPanel {
        palette.show(wmController: controller, mode: mode)
        let panel = try XCTUnwrap(NSApp.windows.first { $0.delegate === palette } as? NSPanel)
        panel.isReleasedWhenClosed = false
        self.panel = panel
        layout()
        return panel
    }

    func layout() {
        panel?.contentView?.needsLayout = true
        panel?.contentView?.layoutSubtreeIfNeeded()
        panel?.displayIfNeeded()
    }

    func insertText(_ text: String) throws {
        let panel = try XCTUnwrap(panel)
        let editor = try XCTUnwrap(
            panel.firstResponder as? NSTextView,
            "visible=\(palette.isVisible) key=\(panel.isKeyWindow) responder=\(String(describing: panel.firstResponder))"
        )
        XCTAssertTrue(editor.isFieldEditor)
        editor.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    func cleanup() {
        if palette.isVisible {
            palette.toggle(wmController: controller)
        }
        if let panel {
            registry.unregister(panel)
            panel.close()
            panel.contentView = nil
            panel.delegate = nil
        }
        try? FileManager.default.removeItem(at: root)
    }
}
