// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import AppKit
import SwiftUI

struct AdvancedSettingsPage: View {
    @Bindable var settings: SettingsStore
    @Bindable var controller: WMController
    @State private var fileStatus: SettingsFileStatus?
    private var configuration: ShellConfigurationCoordinator {
        controller.workspaceBarManager.shellConfiguration
    }

    private var menu: StatusMenuModel? {
        controller.statusBarController?.settingsMenuModel
    }

    var body: some View {
        Form {
            Section("Configuration Files") {
                HStack {
                    Button("Open Config File") { fileAction(.open) }
                    Button("Open Style File") { openStyleFile() }
                    Menu("Open Theme File") {
                        ForEach(configuration.themes, id: \.self) { name in
                            if let source = configuration.config.themeFile(named: name) {
                                Button {
                                    openThemeFile(source)
                                } label: {
                                    if name == configuration.config.themeName {
                                        Label(ShellStyleText.paletteTitle(name), systemImage: "checkmark")
                                    } else {
                                        Text(ShellStyleText.paletteTitle(name))
                                    }
                                }
                            }
                        }
                    }
                    .fixedSize()
                }
                Button("Reveal Settings File") { fileAction(.reveal) }
                    .buttonStyle(.link)
                if let fileStatus {
                    Label(fileStatus.message, systemImage: fileStatus.icon).foregroundStyle(fileStatus.color)
                }
            }
            .id("Configuration Files")
            Section("Shell Development") {
                HStack {
                    Button("Open Shell Folder…") { NSWorkspace.shared.open(configuration.shellDirectory) }
                    if let documentation = URL(string: "https://omniwm.app/features/luau-shell/") {
                        Link("Shell Documentation", destination: documentation)
                    }
                }
            }
            .id("Shell Development")
            if let menu, menu.ipcMenuEnabled {
                Section("Automation") {
                    Toggle("Enable IPC", isOn: $settings.ipcEnabled)
                    SettingsCaption(localized: "Allows local commands and scripts to control tinyvm.")
                }
                .id("Automation")
                Section("Command-Line Tools") {
                    if let status = menu.cliStatus {
                        switch status {
                        case let .homebrewManaged(url):
                            LabeledContent("Managed by Homebrew", value: url.path)
                        case let .appManaged(url, onPath):
                            LabeledContent("Installed CLI", value: url.path)
                            if !onPath {
                                SettingsCaption(
                                    localized: "Add the CLI directory to your PATH to use omniwmctl in Terminal."
                                )
                            }
                            Button("Remove CLI from PATH…") { menu.removeCLI() }
                        case let .notInstalled(url, _):
                            LabeledContent("CLI Location", value: url.path)
                            Button("Install CLI to PATH…") { menu.installCLI() }
                        case let .conflict(url):
                            Label(
                                String(localized: "Another file occupies \(url.path)."),
                                systemImage: "exclamationmark.triangle"
                            )
                        }
                    }
                }
                .id("Command-Line Tools")
            }
        }
        .formStyle(.grouped)
        .task {
            do { try await configuration.ensureLoaded() }
            catch { fileStatus = .error(error.localizedDescription) }
        }
        .onAppear {
            menu?.refreshCLIStatus()
        }
    }

    private func openStyleFile() {
        let url = configuration.shellDirectory.appendingPathComponent("shell.toml")
        do {
            if !FileManager.default.fileExists(atPath: url.path) {
                try Data().write(to: url, options: .withoutOverwriting)
            }
            openFile(url)
        } catch { fileStatus = .error(error.localizedDescription) }
    }

    private func openThemeFile(_ source: URL) {
        // Local overrides take precedence over managed and bundled palettes.
        let directory = configuration.shellDirectory.appendingPathComponent("themes", isDirectory: true)
        let target = directory.appendingPathComponent(source.lastPathComponent)
        do {
            if !FileManager.default.fileExists(atPath: target.path) {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: source, to: target)
            }
            openFile(target)
        } catch { fileStatus = .error(error.localizedDescription) }
    }

    private func openFile(_ url: URL) {
        fileStatus = NSWorkspace.shared.open(url) ? nil : .error("Could not open \(url.lastPathComponent).")
    }

    private func fileAction(_ action: SettingsFileAction) {
        do { fileStatus = try SettingsFileWorkflow.perform(action, settings: settings) }
        catch { fileStatus = .error(error.localizedDescription) }
    }
}
