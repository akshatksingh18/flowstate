import Foundation

/// The App Group the widget check shares with its widget. The signer may rename it: Impactor
/// appends the team ID, so the granted name is read from the embedded provisioning profile.
enum SharedGroup {
    static let requested = "group.com.akshat.personal.widgetcheck"
    static let fileName = "last-opened.txt"

    enum ProfileError: Error, CustomStringConvertible {
        case noPlist
        case unreadable(String)

        var description: String {
            switch self {
            case .noPlist: "the profile holds no property list"
            case .unreadable(let reason): "the profile could not be read: \(reason)"
            }
        }
    }

    /// The App Groups a provisioning profile grants; empty when the profile grants none.
    static func grantedGroups(profile: Data) throws -> [String] {
        guard let start = profile.range(of: Data("<?xml".utf8)),
              let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex)
        else { throw ProfileError.noPlist }
        let plist: Any
        do {
            plist = try PropertyListSerialization.propertyList(
                from: profile[start.lowerBound..<end.upperBound], format: nil)
        } catch {
            throw ProfileError.unreadable(error.localizedDescription)
        }
        let entitlements = (plist as? [String: Any])?["Entitlements"] as? [String: Any]
        return entitlements?["com.apple.security.application-groups"] as? [String] ?? []
    }

    /// The shared group among the granted ones: the requested name, or the shortest granted name
    /// that extends it (Impactor also adds a longer default group per bundle).
    static func choose(from granted: [String]) -> String? {
        granted
            .filter { $0 == requested || $0.hasPrefix(requested + ".") }
            .min { $0.count < $1.count }
    }

    /// What this bundle's signature grants: its profile's groups, or nil without a profile
    /// (simulator, ad-hoc signature).
    static func grantedForThisBundle() throws -> [String]? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision") else {
            return nil
        }
        return try grantedGroups(profile: Data(contentsOf: url))
    }

    /// The shared file, or why there is none.
    static func sharedFile() -> Result<URL, SharedError> {
        let group: String
        do {
            guard let granted = try grantedForThisBundle() else {
                return containerFile(for: requested)
            }
            guard let chosen = choose(from: granted) else {
                return .failure(.noGroup(granted))
            }
            group = chosen
        } catch {
            return .failure(.profile(String(describing: error)))
        }
        return containerFile(for: group)
    }

    private static func containerFile(for group: String) -> Result<URL, SharedError> {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else {
            return .failure(.noContainer(group))
        }
        return .success(container.appendingPathComponent(fileName))
    }

    enum SharedError: Error, CustomStringConvertible {
        case noGroup([String])
        case noContainer(String)
        case profile(String)

        var description: String {
            switch self {
            case .noGroup(let granted):
                granted.isEmpty ? "no App Group in the profile" : "no matching group in \(granted.joined(separator: ", "))"
            case .noContainer(let group): "no container for \(group)"
            case .profile(let reason): reason
            }
        }
    }
}
