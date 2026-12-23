import Foundation
import Security
import CryptoKit

enum KeychainStore {
    private static let service = "com.moein.loom.ssh"

    static func saveSecret(_ value: String, for account: String) {
        let data = Data(value.utf8)
        deleteSecret(for: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func loadSecret(for account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let str = String(data: data, encoding: .utf8) else {
            return ""
        }
        return str
    }

    static func deleteSecret(for account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary, nil)
    }

    static func generateEd25519Keypair() -> (privateKeyPEM: String, publicKeyOpenSSH: String) {
        let key = Curve25519.Signing.PrivateKey()
        let rawPriv = key.rawRepresentation
        let rawPub = key.publicKey.rawRepresentation

        // Minimal OpenSSH Ed25519 public key format
        var blob = Data()
        func appendString(_ s: Data) {
            var len = UInt32(s.count).bigEndian
            blob.append(Data(bytes: &len, count: 4))
            blob.append(s)
        }
        appendString(Data("ssh-ed25519".utf8))
        appendString(rawPub)
        let pubLine = "ssh-ed25519 \(blob.base64EncodedString()) loom@iphone"

        // Store raw base64 private seed wrapped clearly for export/reference
        let privB64 = rawPriv.base64EncodedString()
        let privText = """
        -----BEGIN LOOM ED25519 PRIVATE KEY-----
        \(privB64)
        -----END LOOM ED25519 PRIVATE KEY-----
        """
        return (privText, pubLine)
    }
}
