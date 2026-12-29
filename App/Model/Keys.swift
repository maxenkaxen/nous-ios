import Foundation
import Security

/// Serverns adress och nyckel, i telefonens nyckelring. Lämnar aldrig telefonen.
enum Keys {
    private struct Saved: Codable { let server: URL; let token: String }
    private static let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "se.nous.app", kSecAttrAccount: "server"]

    static func load() -> HTTPService? {
        var item: CFTypeRef?
        let find = query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(find as CFDictionary, &item) == errSecSuccess, let data = item as? Data, let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
        return HTTPService(server: saved.server, token: saved.token)
    }

    static func save(_ service: HTTPService) -> Bool {
        clear()
        guard let data = try? JSONEncoder().encode(Saved(server: service.server, token: service.token)) else { return false }
        let add = query.merging([kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { $1 }
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func clear() { SecItemDelete(query as CFDictionary) }
}
