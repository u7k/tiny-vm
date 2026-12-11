// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM

import SwiftUI

struct ShellWidgetLibrary: View {
    let editor: ShellDesktopEditor
    let target: ShellDesktopEditor.LibraryTarget
    let options: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query: String
    @State private var adding = false
    @State private var statuses: [String: (state: String, error: String?)] = [:]

    init(
        editor: ShellDesktopEditor, target: ShellDesktopEditor.LibraryTarget,
        query: String = "", options: @escaping (String) -> Void = { _ in }
    ) {
        self.editor = editor
        self.target = target
        self.options = options
        _query = State(initialValue: query)
    }

    private var entries: [ShellDesktopEditor.LibraryEntry] {
        editor.libraryEntries(target)
    }

    var body: some View {
        let entries = self.entries
        let matches = entries.filter {
            query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)
                || $0.summary.localizedCaseInsensitiveContains(query)
        }
        VStack(alignment: .leading, spacing: 12) {
            Text(target == .island ? String(localized: "Add Island Widget") : String(localized: "Add Widget"))
                .font(.title2.bold())
            TextField("Search widgets", text: $query).textFieldStyle(.roundedBorder)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(matches) { entry in row(entry) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let problem = editor.problem { message(problem) }
            if let problem = editor.metadataProblem { message(problem) }
            HStack {
                Spacer()
                if adding { ProgressView().controlSize(.small) }
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).disabled(adding)
            }
        }
        .padding(20)
        .frame(minWidth: 380, idealWidth: 480, minHeight: 400, idealHeight: 460)
        .interactiveDismissDisabled(adding)
        .onChange(of: editor.selectedStyle, initial: true) { refreshStatuses() }
        .onReceive(NotificationCenter.default.publisher(for: .shellWidgetsDidChange)) { _ in
            refreshStatuses()
        }
    }

    private func row(_ entry: ShellDesktopEditor.LibraryEntry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: entry.icon).frame(width: 20)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title).fontWeight(.medium)
                Text(entry.summary).font(.caption).foregroundStyle(.secondary)
                if let reason = entry.problem { message(reason) }
                if editor.scope == .active, let status = statuses[entry.name] {
                    Text(ShellWidgetSettingsModel.title(status.state)).font(.caption).foregroundStyle(.secondary)
                    if let error = status.error { message(error) }
                }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 6) {
                if target == .bar {
                    Menu("Add to") {
                        ForEach(ShellLane.allCases, id: \.self) { lane in
                            Button(ShellBarLayout.side(
                                lane, vertical: ShellBarLayout.vertical(editor.barSettings, on: editor.monitors)
                            )) { add(entry.name, lane: lane) }
                        }
                    }
                    .fixedSize().disabled(adding || !entry.available)
                } else {
                    Button("Add") { add(entry.name) }
                        .disabled(adding || !entry.available)
                }
                if target != .island {
                    Button("Options…") {
                        options(entry.name)
                        dismiss()
                    }
                    .disabled(adding)
                }
            }
        }
    }

    private func refreshStatuses() {
        statuses = Dictionary(uniqueKeysWithValues: entries.compactMap { entry in
            editor.status(for: entry.name).map { (entry.name, $0) }
        })
    }

    private func add(_ name: String, lane: ShellLane = .trailing) {
        adding = true
        Task {
            if await editor.libraryAdd(name, to: target, lane: lane) { dismiss() }
            adding = false
        }
    }

    private func message(_ problem: String) -> some View {
        Text(problem).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    func shellWidgetLibrary(
        editor: ShellDesktopEditor, target: ShellDesktopEditor.LibraryTarget, isPresented: Binding<Bool>
    ) -> some View {
        modifier(ShellWidgetLibraryPresentation(editor: editor, target: target, presented: isPresented))
    }
}

private struct ShellWidgetLibraryPresentation: ViewModifier {
    let editor: ShellDesktopEditor
    let target: ShellDesktopEditor.LibraryTarget
    @Binding var presented: Bool
    @State private var pendingOptions: String?

    func body(content: Content) -> some View {
        content.sheet(isPresented: $presented, onDismiss: {
            guard let widget = pendingOptions else { return }
            pendingOptions = nil
            Task { await editor.showOptions(widget) }
        }, content: {
            ShellWidgetLibrary(editor: editor, target: target) { pendingOptions = $0 }
        })
    }
}
