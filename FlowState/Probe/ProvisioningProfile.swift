import Foundation

/// What the signer granted this installed build, read from the provisioning profile inside the
/// bundle. The phase 1 question is whether a free Personal Team profile made by Sideloadly carries
/// the HealthKit entitlements; this answers it on the phone, whoever signed the app.
///
/// Foundation only, so every rule here is testable from synthetic data.
struct ProvisioningProfile: Equatable {
    let expiry: Date?
    let healthKit: Bool
    let healthKitBackgroundDelivery: Bool
    /// Granted entitlement names, without the ones that carry the signer's team or app ID, so a
    /// screenshot of the probe stays safe to share.
    let entitlementKeys: [String]

    static let identifyingKeys: Set<String> = [
        "application-identifier",
        "com.apple.developer.team-identifier",
        "keychain-access-groups",
    ]

    /// A profile is a CMS-signed container with a plain XML property list inside. The file is
    /// already inside our own signed bundle, so take the plist by its delimiters instead of
    /// verifying the signature.
    static func parse(_ data: Data) -> ProvisioningProfile? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), options: [], in: start.lowerBound..<data.endIndex),
              let parsed = try? PropertyListSerialization.propertyList(
                  from: data.subdata(in: start.lowerBound..<end.upperBound), options: [], format: nil),
              let fields = parsed as? [String: Any]
        else { return nil }
        let entitlements = fields["Entitlements"] as? [String: Any] ?? [:]
        return ProvisioningProfile(
            expiry: fields["ExpirationDate"] as? Date,
            healthKit: (entitlements["com.apple.developer.healthkit"] as? Bool) == true,
            healthKitBackgroundDelivery:
                (entitlements["com.apple.developer.healthkit.background-delivery"] as? Bool) == true,
            entitlementKeys: entitlements.keys.filter { !identifyingKeys.contains($0) }.sorted()
        )
    }

    /// The installed profile, or nil in the simulator and in unsigned builds.
    static func installed(bundle: Bundle = .main) -> ProvisioningProfile? {
        guard let url = bundle.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return parse(data)
    }

    /// Whole days left, rounded down, so 2.9 days reads as 2 and the warning is never late.
    func daysLeft(now: Date) -> Int? {
        expiry.map { Int(($0.timeIntervalSince(now) / 86_400).rounded(.down)) }
    }
}
