// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
// Modified by tinyvm on 2026-12-07.

import AppKit
import ApplicationServices
import CoreGraphics
import IOKit.hidsystem
import Observation
import SwiftUI

enum LaunchPermissionKind: CaseIterable, Identifiable {
    case accessibility
    case inputMonitoring
    case screenRecording

    var id: Self {
        self
    }

    var title: String {
        switch self {
        case .accessibility: String(localized: "Accessibility")
        case .inputMonitoring: String(localized: "Input Monitoring")
        case .screenRecording: String(localized: "Screen Recording")
        }
    }

    var systemImage: String {
        switch self {
        case .accessibility: "macwindow"
        case .inputMonitoring: "keyboard"
        case .screenRecording: "rectangle.inset.filled"
        }
    }

    var detail: String {
        switch self {
        case .accessibility:
            String(
                localized: "Lets tinyvm focus, move, and resize windows."
            )
        case .inputMonitoring:
            String(
                localized: "Lets tinyvm receive keyboard, mouse, and trackpad input."
            )
        case .screenRecording:
            String(
                localized: "Shows window thumbnails, drag previews, and hidden menu bar icons."
            )
        }
    }

    var settingsURL: URL? {
        let pane = switch self {
        case .accessibility: "Privacy_Accessibility"
        case .inputMonitoring: "Privacy_ListenEvent"
        case .screenRecording: "Privacy_ScreenCapture"
        }
        return URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(pane)")
    }
}

struct LaunchPermissionSnapshot: Equatable {
    var accessibilityGranted: Bool
    var inputMonitoringGranted: Bool
    var screenRecordingGranted: Bool

    var allGranted: Bool {
        accessibilityGranted && inputMonitoringGranted && screenRecordingGranted
    }

    func isGranted(_ kind: LaunchPermissionKind) -> Bool {
        switch kind {
        case .accessibility: accessibilityGranted
        case .inputMonitoring: inputMonitoringGranted
        case .screenRecording: screenRecordingGranted
        }
    }
}

struct LaunchPermissionEnvironment {
    let accessibilityGranted: @MainActor () -> Bool
    let requestAccessibility: @MainActor () -> Void
    let inputMonitoringStatus: @MainActor () -> IOHIDAccessType
    let requestInputMonitoring: @MainActor () -> Void
    let screenRecordingGranted: @MainActor () -> Bool
    let requestScreenRecording: @MainActor () -> Void

    @MainActor
    static var live: Self {
        Self(
            accessibilityGranted: AXIsProcessTrusted,
            requestAccessibility: {
                let options: NSDictionary = [axTrustedCheckOptionPrompt as NSString: true]
                _ = AXIsProcessTrustedWithOptions(options)
            },
            inputMonitoringStatus: { IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) },
            requestInputMonitoring: { _ = HotkeyCenter.requestInputMonitoringAccess() },
            screenRecordingGranted: { ScreenCapturePermissionMonitor.shared.refresh() },
            requestScreenRecording: { _ = CGRequestScreenCaptureAccess() }
        )
    }

    @MainActor
    func snapshot() -> LaunchPermissionSnapshot {
        LaunchPermissionSnapshot(
            accessibilityGranted: accessibilityGranted(),
            inputMonitoringGranted: inputMonitoringStatus() == kIOHIDAccessTypeGranted,
            screenRecordingGranted: screenRecordingGranted()
        )
    }
}

@MainActor @Observable
final class LaunchPermissionsModel {
    private(set) var snapshot: LaunchPermissionSnapshot
    @ObservationIgnored private let environment: LaunchPermissionEnvironment

    init(environment: LaunchPermissionEnvironment = .live) {
        self.environment = environment
        snapshot = environment.snapshot()
    }

    var needsPrompt: Bool { !snapshot.allGranted }

    func refresh() {
        snapshot = environment.snapshot()
    }

    func requestInputMonitoringIfUndetermined() {
        guard environment.inputMonitoringStatus() == kIOHIDAccessTypeUnknown else { return }
        request(.inputMonitoring)
    }

    func request(_ kind: LaunchPermissionKind) {
        refresh()
        guard !snapshot.isGranted(kind) else { return }
        switch kind {
        case .accessibility: environment.requestAccessibility()
        case .inputMonitoring: environment.requestInputMonitoring()
        case .screenRecording: environment.requestScreenRecording()
        }
        refresh()
    }

    func confirmStart() -> Bool {
        refresh()
        return snapshot.allGranted
    }
}

@MainActor
final class LaunchPermissionsWindowController {
    private let presenter: HostedWindowPresenter
    private let model: LaunchPermissionsModel
    private var startAction: (@MainActor () -> Void)?
    private var quitAction: (@MainActor () -> Void)?

    init(
        environment: LaunchPermissionEnvironment = .live,
        ownedWindowRegistry: OwnedWindowRegistry = .shared
    ) {
        presenter = HostedWindowPresenter(ownedWindowRegistry: ownedWindowRegistry)
        model = LaunchPermissionsModel(environment: environment)
    }

    var needsPrompt: Bool {
        model.needsPrompt
    }

    func show(
        onStart: @escaping @MainActor () -> Void,
        onQuit: @escaping @MainActor () -> Void
    ) {
        startAction = onStart
        quitAction = onQuit
        model.refresh()
        presenter.present(
            title: String(localized: "tinyvm Permissions"),
            styleMask: [.titled],
            contentSize: NSSize(width: LaunchPermissionsView.width, height: 1),
            minSize: NSSize(width: LaunchPermissionsView.width, height: 1),
            configure: { window in
                if let content = window.contentView { window.setContentSize(content.fittingSize) }
                window.collectionBehavior = [.moveToActiveSpace]
            },
            onWillClose: { [weak self] in
                self?.clearActions()
            },
            content: {
                LaunchPermissionsView(
                    model: model,
                    onStart: { [weak self] in self?.start() },
                    onQuit: { [weak self] in self?.quit() }
                )
            }
        )
    }

    private func start() {
        guard let startAction, model.confirmStart() else { return }
        clearActions()
        presenter.close()
        startAction()
    }

    private func quit() {
        guard let quitAction else { return }
        clearActions()
        presenter.close()
        quitAction()
    }

    private func clearActions() {
        startAction = nil
        quitAction = nil
    }
}

struct LaunchPermissionsView: View {
    static let width: CGFloat = 530

    let model: LaunchPermissionsModel
    let onStart: @MainActor () -> Void
    let onQuit: @MainActor () -> Void

    var body: some View {
        VStack(spacing: 0) {
            GroupBox {
                VStack(spacing: 0) {
                    ForEach(LaunchPermissionKind.allCases) { kind in
                        if kind != .accessibility { Divider() }
                        let granted = model.snapshot.isGranted(kind)
                        LaunchPermissionRow(
                            kind: kind,
                            granted: granted,
                            onRequest: { model.request(kind) }
                        )
                    }
                }
            }

            HStack(spacing: 12) {
                Button("Quit", action: onQuit)
                Spacer()
                if model.snapshot.allGranted {
                    Button("Check Again", action: model.refresh)
                    Button("Continue", action: onStart)
                        .buttonStyle(.glassProminent)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Check Again", action: model.refresh)
                        .buttonStyle(.glassProminent)
                        .keyboardShortcut(.defaultAction)
                    Button("Continue", action: onStart)
                        .disabled(true)
                }
            }
            .buttonStyle(.glass)
            .padding(.top, 16)
        }
        .padding(20)
        .frame(width: LaunchPermissionsView.width)
        .fixedSize(horizontal: false, vertical: true)
        .task {
            model.requestInputMonitoringIfUndetermined()
            while !Task.isCancelled {
                model.refresh()
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refresh()
        }
    }
}

private struct LaunchPermissionRow: View {
    let kind: LaunchPermissionKind
    let granted: Bool
    let onRequest: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: kind.systemImage)
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(kind.title).font(.headline)
                    if granted {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, .green)
                            .accessibilityLabel(String(localized: "Granted"))
                    } else {
                        Text(String(localized: "Not Granted"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(.orange.opacity(0.14), in: Capsule())
                    }
                }
                Text(kind.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 250, alignment: .leading)
            }

            Spacer(minLength: 0)

            if !granted {
                HStack(spacing: 6) {
                    Button("Grant Access", action: onRequest)
                        .accessibilityLabel("Grant \(kind.title) access")
                    if let settingsURL = kind.settingsURL {
                        Button("Open Settings") {
                            if kind == .inputMonitoring { onRequest() }
                            NSWorkspace.shared.open(settingsURL)
                        }
                        .accessibilityLabel("Open \(kind.title) settings")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, kind == .accessibility ? 11 : 14)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}
