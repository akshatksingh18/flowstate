import Foundation

/// The App Group FlowState shares with its widgets. The signer may rename it (Impactor appends the
/// team ID), so the granted name is read from the embedded provisioning profile. A build without a
/// group (the plain IPA, the simulator) has no shared file and the widgets show nothing new.
enum SharedGroup {
    static let requested = "group.com.akshat.personal.flowstate"
    static let fileName = "today.json"

    /// The App Groups a provisioning profile grants; empty when it grants none, nil when the data
    /// holds no readable property list.
    static func grantedGroups(profile: Data) -> [String]? {
        guard let start = profile.range(of: Data("<?xml".utf8)),
              let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: profile[start.lowerBound..<end.upperBound], format: nil)
        else { return nil }
        let entitlements = (plist as? [String: Any])?["Entitlements"] as? [String: Any]
        return entitlements?["com.apple.security.application-groups"] as? [String] ?? []
    }

    /// The requested name, or the shortest granted name that extends it (Impactor also adds a
    /// longer default group per bundle).
    static func choose(from granted: [String]) -> String? {
        granted.filter { $0 == requested || $0.hasPrefix(requested + ".") }.min { $0.count < $1.count }
    }

    /// The shared file of this bundle's group, or nil without one.
    static func file(bundle: Bundle = .main) -> URL? {
        let group: String
        if let url = bundle.url(forResource: "embedded", withExtension: "mobileprovision") {
            guard let data = try? Data(contentsOf: url), let granted = grantedGroups(profile: data),
                  let chosen = choose(from: granted) else { return nil }
            group = chosen
        } else {
            group = requested
        }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent(fileName)
    }

    static func read(bundle: Bundle = .main) -> WidgetSnapshot? {
        guard let url = file(bundle: bundle), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
