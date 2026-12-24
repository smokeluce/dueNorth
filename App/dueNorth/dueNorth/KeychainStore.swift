import Foundation
import Security

enum KeychainStore {
    private static let service = "dueNorth-library"
    static func save(account: String, password: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service,
                                kSecAttrAccount as String: account]
        SecItemDelete(q as CFDictionary)
        var add = q
        add[kSecValueData as String] = password.data(using: .utf8)
        SecItemAdd(add as CFDictionary, nil)
        UserDefaults.standard.set(account, forKey: "keychainAccount")
    }
    static func load() -> (String, String)? {
        guard let account = UserDefaults.standard.string(forKey: "keychainAccount") else { return nil }
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service,
                                kSecAttrAccount as String: account,
                                kSecReturnData as String: true]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data,
              let pw = String(data: data, encoding: .utf8) else { return nil }
        return (account, pw)
    }
}
