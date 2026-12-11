// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit
import SwiftUI

struct GeneralSettingsTab: View {
    @Bindable var settings: SettingsStore
    @Bindable var controller: WMController
    @State private var loginItems = LoginItemManager()

    @State private var checkingUpdates = false
    @State private var updateMessage: String?

    private func checkForUpdates() async {
        defer { checkingUpdates = false }
        do {
            _ = try await GitHubReleaseService().fetchLatestRelease(forCanary: false)
            AppUpdates.checkManually()
        } catch UpdateCoordinatorError.badStatus(404) {
            updateMessage = "No releases yet."
        } catch {
            updateMessage = "Could not check for updates. " + error.localizedDescription
        }
    }

    var body: some View {
        let startAtLogin = Binding(get: { loginItems.isEnabled }, set: { loginItems.setEnabled($0) })
        Form {
            Section("Startup") {
                Toggle("Start at Login", isOn: startAtLogin)
                    .id("Start at Login")
                    .onAppear { loginItems.refresh() }
                    .onReceive(
                        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
                    ) { _ in
                        loginItems.refresh()
                    }
                if loginItems.requiresApproval {
                    Button("Open Login Items Settings...") {
                        LoginItemManager.openLoginItemsSettings()
                    }
                    .id("Open Login Items Settings...")
                    SettingsCaption(
                        localized: "macOS needs your approval before tinyvm can start at login. Approve it under System Settings > General > Login Items."
                    )
                }
                if let loginItemError = loginItems.lastErrorDescription {
                    SettingsCaption(localized: "Could not update the login item: \(loginItemError)")
                }
                SettingsCaption(localized: "Launches tinyvm automatically when you log in.")
                Button("Check for Updates...") {
                    checkingUpdates = true
                    updateMessage = nil
                    Task { await checkForUpdates() }
                }
                .id("Check for Updates")
                .disabled(checkingUpdates)
                if checkingUpdates {
                    ProgressView().controlSize(.small)
                } else if let updateMessage {
                    Text(updateMessage).font(.caption).foregroundStyle(.secondary)
                }
            }
            .id("Startup")

            Section("Quick Settings") {
                ForEach(StatusMenuModel.quickSettings(settings: settings, controller: controller)) { tile in
                    Toggle(isOn: tile.isOn) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tile.control.label)
                                SettingsCaption(tile.control.explanation)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } icon: {
                            Image(systemName: tile.control.icon)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .accessibilityLabel(Text(tile.control.accessibilityName))
                    .accessibilityHint(Text(tile.control.explanation))
                    .id(tile.id)
                }
            }
            .id("Quick Settings")
        }
        .formStyle(.grouped)
    }
}
