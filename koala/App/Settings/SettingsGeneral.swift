import AppKit
import BrowserKit
import Eucalyptus
import SwiftUI

/// The fixed rows of each section. Lists (keywords, extensions) build their entries from live data.
@MainActor
enum SettingEntries {
    static let searchEngine = SettingEntry(
        id: "search-engine", section: .general, title: "Search engine",
        detail: "Where searches from the address field and command bar go.",
        terms: Preferences.searchEngines.map(\.name) + ["query"])
    static let suggestions = SettingEntry(
        id: "suggestions", section: .general, title: "Suggestions while typing",
        detail: "Sends what you type in the address field and command bar to your search engine.",
        terms: ["autocomplete", "privacy", "web"])
    static let defaultBrowser = SettingEntry(
        id: "default-browser", section: .general, title: "Default browser",
        terms: ["links", "open", "system"])
    static let startup = SettingEntry(
        id: "startup", section: .general, title: "At startup",
        detail: "Recently closed tabs and windows stay available either way.",
        terms: ["launch", "restore", "session", "windows", "tabs", "open"])
    static let restoreWithin = SettingEntry(
        id: "restore-within", section: .general, title: "Restore if quit within",
        detail: "After a longer break, Koala starts with a new window instead.",
        terms: ["launch", "restore", "session", "windows", "tabs", "time", "hour", "expire"])
    static let tabSleep = SettingEntry(
        id: "tab-sleep", section: .general, title: "Sleep background tabs",
        detail: "Frees a tab’s memory after it sits unseen this long. It reloads when you return. Tabs that are pinned, playing sound, or holding typed text stay awake.",
        terms: ["memory", "performance", "idle", "suspend", "discard", "battery"])
    static let downloads = SettingEntry(
        id: "download-folder", section: .general, title: "Download to",
        terms: ["downloads", "folder", "save", "files", "location"])
    static let general = [searchEngine, suggestions, defaultBrowser, startup, restoreWithin, tabSleep, downloads]

    static let importData = SettingEntry(
        id: "import", section: .data, title: "Import",
        detail: "Bookmarks and history from a Chrome or Brave profile. For Arc or Safari, choose their bookmarks file.",
        terms: ["chrome", "brave", "arc", "safari", "bookmarks", "history"])
    static var bookmarksBar: SettingEntry { SettingEntry(
        id: "bookmarks-bar", section: .data, title: "Show bookmarks bar",
        detail: "A row of bookmarks under the toolbar." + (MenuShortcuts.text(for: #selector(BrowserWindowController.toggleBookmarksBar(_:)))
            .map { " \($0) shows or hides it." } ?? ""),
        terms: ["bookmarks", "toolbar"]) }
    static let clearHistory = SettingEntry(
        id: "clear-history", section: .data, title: "Clear history",
        detail: "Removes visited pages from history and address suggestions. Bookmarks and open tabs stay.",
        terms: ["delete", "privacy", "visited"])
    static var data: [SettingEntry] { [importData, bookmarksBar, clearHistory] }
}

// MARK: General

struct GeneralSettings: View {
    @State private var template = Preferences.searchTemplate
    @State private var restoresSession = Preferences.restoresSession
    @State private var restoreWithinMinutes = Preferences.restoreWithinMinutes
    @State private var sleepMinutes = Preferences.tabSleepMinutes
    @State private var downloadFolder = Preferences.downloadFolder
    @State private var suggestions = Preferences.webSuggestions
    @State private var isDefault = false

    private var engine: (name: String, template: String, suggestions: String?)? {
        Preferences.searchEngines.first { $0.template == template }
    }

    private var offersSuggestions: Bool { engine?.suggestions != nil }

    private var suggestionsDetail: String {
        guard offersSuggestions, let engine else {
            return "Koala doesn’t get suggestions from \(engine?.name ?? "this search engine"), so nothing you type is sent until you search."
        }
        return "Sends what you type in the address field and command bar to \(engine.name)."
    }

    var body: some View {
        VStack(spacing: 0) {
            SettingRow(SettingEntries.searchEngine) {
                Picker("Search engine", selection: $template) {
                    ForEach(Preferences.searchEngines, id: \.template) { engine in Text(engine.name).tag(engine.template) }
                }
                .labelsHidden()
                .onChange(of: template) { _, value in Preferences.searchTemplate = value }
            }
            SettingRow(SettingEntries.suggestions, detail: { SettingDetail(text: suggestionsDetail) }) {
                Toggle("Suggestions while typing", isOn: offersSuggestions ? $suggestions : .constant(false))
                    .settingsSwitch()
                    .disabled(!offersSuggestions)
                    .onChange(of: suggestions) { _, value in Preferences.webSuggestions = value }
            }
            SettingRow(SettingEntries.defaultBrowser) {
                if isDefault {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(nsColor: Theme.pass)).accessibilityHidden(true)
                        Text("Koala is your default browser").foregroundStyle(settingsSecondary)
                    }
                    .font(.system(size: 12))
                } else {
                    Button("Make Koala the Default") {
                        Task {
                            try? await NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpenURLsWithScheme: "http")
                            checkDefault()
                        }
                    }
                }
            }
            SettingRow(SettingEntries.startup) {
                Picker("At startup", selection: $restoresSession) {
                    Text("Restore windows and tabs").tag(true)
                    Text("Open a new window").tag(false)
                }
                .labelsHidden()
                .onChange(of: restoresSession) { _, value in Preferences.restoresSession = value }
            }
            SettingRow(SettingEntries.restoreWithin) {
                Picker("Restore if quit within", selection: $restoreWithinMinutes) {
                    Text("15 minutes").tag(15)
                    Text("1 hour").tag(60)
                    Text("1 day").tag(1440)
                    Text("1 week").tag(10080)
                    Text("Any time").tag(0)
                }
                .labelsHidden()
                .disabled(!restoresSession)
                .onChange(of: restoreWithinMinutes) { _, value in Preferences.restoreWithinMinutes = value }
            }
            SettingRow(SettingEntries.tabSleep) {
                Picker("Sleep background tabs", selection: $sleepMinutes) {
                    Text("After 15 minutes").tag(15)
                    Text("After 30 minutes").tag(30)
                    Text("After 1 hour").tag(60)
                    Text("After 2 hours").tag(120)
                    Text("Never").tag(0)
                }
                .labelsHidden()
                .onChange(of: sleepMinutes) { _, value in Preferences.tabSleepMinutes = value }
            }
            SettingRow(SettingEntries.downloads) {
                Text((downloadFolder.path as NSString).abbreviatingWithTildeInPath)
                    .font(.mono(size: 11)).foregroundStyle(settingsSecondary)
                    .lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(downloadFolder.path)
            } control: {
                HStack(spacing: 8) {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([downloadFolder]) }
                    Button("Choose…", action: chooseDownloadFolder)
                }
            }
        }
        .onAppear(perform: checkDefault)
        // The default can change in System Settings while the tab stays open.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in checkDefault() }
    }

    private func chooseDownloadFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Use Folder"
        panel.directoryURL = downloadFolder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Preferences.downloadFolder = url
        downloadFolder = url
    }

    private func checkDefault() {
        let handler = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!)
        isDefault = handler?.standardizedFileURL == Bundle.main.bundleURL.standardizedFileURL
    }
}

// MARK: Browsing data

struct BrowsingDataSettings: View {
    /// Read here so the menu command in any window keeps the switch current.
    @AppStorage("ShowBookmarksBar") private var showsBookmarksBar = false

    var body: some View {
        VStack(spacing: 0) {
            SettingRow(SettingEntries.importData) {
                HStack(spacing: 8) {
                    Button("Chrome…") { send(#selector(BrowserWindowController.importFromChrome(_:))) }
                    Button("Brave…") { send(#selector(BrowserWindowController.importFromBrave(_:))) }
                    Button("Bookmarks File…") { send(#selector(BrowserWindowController.importBookmarksFile(_:))) }
                }
            }
            SettingRow(SettingEntries.bookmarksBar) {
                Toggle("Show bookmarks bar", isOn: Binding(get: { showsBookmarksBar }, set: BrowserWindowController.setBookmarksBar))
                    .settingsSwitch()
            }
            SettingRow(SettingEntries.clearHistory) {
                Button("Clear History…") { send(#selector(AppDelegate.clearHistory(_:))) }
            }
        }
    }

    /// The page lives in a browser window, so the window and app delegate handle these like menu items.
    private func send(_ action: Selector) {
        NSApp.sendAction(action, to: nil, from: nil)
    }
}
