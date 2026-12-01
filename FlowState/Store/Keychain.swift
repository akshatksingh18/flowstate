import Foundation
import Security

/// The automatic backup's password, kept in this iPhone's Keychain only. Reached through closures so
/// tests never need a signed app.
struct PasswordStore {
    var read: () throws -> String?
    var save: (String) throws -> Void
    var delete: () throws -> Void

    struct Failure: LocalizedError, Equatable {
        let status: OSStatus

        var errorDescription: String? {
            let text = SecCopyErrorMessageString(status, nil) as String? ?? "error \(status)"
            return "The password couldn't be kept in the Keychain: \(text)"
        }
    }

    static let keychain = PasswordStore(read: {
        var query = item
        query[kSecReturnData as String] = true
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = found as? Data else { throw Failure(status: status) }
        return String(data: data, encoding: .utf8)
    }, save: { password in
        SecItemDelete(item as CFDictionary)
        var query = item
        query[kSecValueData as String] = Data(password.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw Failure(status: status) }
    }, delete: {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
    })

    private static var item: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "FlowState backup",
         kSecAttrAccount as String: "password"]
    }
}
