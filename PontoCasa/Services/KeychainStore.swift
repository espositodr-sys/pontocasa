import Foundation
import Security
import PontoCasaCore

/// Acesso mínimo ao Keychain, usado para guardar a credencial do PIN.
enum KeychainStore {
    private static let service = "PontoCasa"

    static func set(_ data: Data, account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }

    static func get(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }
}

/// Guarda e confere o PIN pessoal da empregada (somente o hash com sal).
enum PinStore {
    private static func account(for employeeID: UUID) -> String {
        "pin.\(employeeID.uuidString)"
    }

    static func save(pin: String, for employeeID: UUID) throws {
        let credential = PinHasher.makeCredential(pin: pin)
        let data = try JSONEncoder().encode(credential)
        try KeychainStore.set(data, account: account(for: employeeID))
    }

    static func delete(for employeeID: UUID) {
        KeychainStore.delete(account: account(for: employeeID))
    }

    static func hasPin(for employeeID: UUID) -> Bool {
        KeychainStore.get(account: account(for: employeeID)) != nil
    }

    static func verify(pin: String, for employeeID: UUID) -> Bool {
        guard
            let data = KeychainStore.get(account: account(for: employeeID)),
            let credential = try? JSONDecoder().decode(PinCredential.self, from: data)
        else { return false }
        return PinHasher.verify(pin: pin, credential: credential)
    }
}
