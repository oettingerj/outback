import AppKit
import BrowserKit
import Observation
import WebKit

/// Camera, microphone, and location choices, remembered per site across launches. Settings › Sites lists them.
@MainActor
@Observable
final class SitePermissions {
    static let shared = SitePermissions()

    /// "origin|kind" to allowed. `kind` is a `WKMediaCaptureType` raw value, or "location".
    private(set) var decisions: [String: Bool] {
        didSet { UserDefaults.standard.set(decisions, forKey: Self.defaultsKey) }
    }

    private static let defaultsKey = "MediaPermissions"
    private static let locationKind = "location"

    private init() {
        decisions = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: Bool] ?? [:]
    }

    static func key(origin: String, permission: SitePermission) -> String {
        switch permission {
        case .media(let type): "\(origin)|\(type.rawValue)"
        case .location: "\(origin)|\(locationKind)"
        }
    }

    /// The site and what it asked for, for display.
    static func describe(_ key: String) -> (origin: String, device: String) {
        let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
        let kind = parts.count == 2 ? parts[1] : nil
        let permission: SitePermission? = kind == locationKind ? .location
            : kind.flatMap { Int($0) }.flatMap(WKMediaCaptureType.init(rawValue:)).map { .media($0) }
        return (parts.first ?? key, permission.map(deviceName) ?? "Media devices")
    }

    static func deviceName(_ permission: SitePermission) -> String {
        switch permission {
        case .media(.camera): "Camera"
        case .media(.microphone): "Microphone"
        case .media(.cameraAndMicrophone): "Camera and microphone"
        case .media: "Media devices"
        case .location: "Location"
        }
    }

    func decision(origin: String, permission: SitePermission) -> Bool? { decisions[Self.key(origin: origin, permission: permission)] }
    func set(_ allowed: Bool, origin: String, permission: SitePermission) {
        decisions[Self.key(origin: origin, permission: permission)] = allowed
    }
    func set(_ allowed: Bool, key: String) { decisions[key] = allowed }
    func remove(_ key: String) { decisions[key] = nil }
}

/// Page zoom, remembered per site host. Settings › Sites lists it.
@MainActor
@Observable
final class SiteZoom {
    static let shared = SiteZoom()

    private(set) var levels: [String: Double] {
        didSet { UserDefaults.standard.set(levels, forKey: Self.defaultsKey) }
    }

    private static let defaultsKey = "SiteZoom"

    private init() {
        levels = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: Double] ?? [:]
    }

    /// 1 (actual size) is not stored.
    subscript(host: String) -> Double {
        get { levels[host] ?? 1 }
        set { levels[host] = newValue == 1 ? nil : newValue }
    }

    func reset(_ host: String) { levels[host] = nil }
}

/// What Koala does with links of one scheme, set up in Settings › Sites.
struct ExternalLinkRule: Codable, Equatable {
    /// Bring the app to the front once it has the link.
    var focusesApp = true
    /// Close the tab that opened the link (and its window, if it was the last tab). Applies only to a tab opened for the link: no earlier pages, not pinned.
    var closesTab = false
}

/// Link schemes (zed, linear, slack, zoommtg) the user chose to always open in their app without asking,
/// each with its own rule. Settings › Sites lists them.
@MainActor
@Observable
final class ExternalLinkPermissions {
    static let shared = ExternalLinkPermissions()

    private(set) var rules: [String: ExternalLinkRule] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(rules), forKey: Self.rulesKey) }
    }

    var schemes: [String] { rules.keys.sorted() }

    private static let rulesKey = "ExternalLinkRules"
    /// Before rules, the setting was just the schemes to always allow.
    private static let legacyKey = "AlwaysAllowedExternalSchemes"

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.rulesKey),
           let saved = try? JSONDecoder().decode([String: ExternalLinkRule].self, from: data) {
            rules = saved
        } else {
            rules = Dictionary(uniqueKeysWithValues: (UserDefaults.standard.stringArray(forKey: Self.legacyKey) ?? [])
                .map { ($0, ExternalLinkRule()) })
        }
    }

    func rule(for url: URL) -> ExternalLinkRule? { url.scheme.flatMap { rules[$0.lowercased()] } }
    func isAllowed(_ url: URL) -> Bool { rule(for: url) != nil }
    func allow(_ url: URL) { if let scheme = url.scheme?.lowercased(), rules[scheme] == nil { rules[scheme] = ExternalLinkRule() } }
    func remove(_ scheme: String) { rules[scheme] = nil }

    /// Adds a rule for what the user typed (`linear`, `linear:`, `linear://`). False when that isn't an app scheme.
    @discardableResult
    func add(_ input: String) -> Bool {
        var scheme = input.trimmingCharacters(in: .whitespaces).lowercased()
        if let range = scheme.range(of: ":") { scheme = String(scheme[..<range.lowerBound]) }
        guard let first = scheme.first, first.isLetter,
              scheme.allSatisfy({ $0.isLetter || $0.isNumber || "+-.".contains($0) }),
              ExternalApp.isAppScheme(scheme) else { return false }
        if rules[scheme] == nil { rules[scheme] = ExternalLinkRule() }
        return true
    }

    func update(_ scheme: String, _ change: (inout ExternalLinkRule) -> Void) {
        guard var rule = rules[scheme] else { return }
        change(&rule)
        rules[scheme] = rule
    }
}
