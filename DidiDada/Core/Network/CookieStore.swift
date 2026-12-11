import Foundation
import Security

enum KeychainStore {
    private static let service = "com.kian.dididada.credentials"

    static func set(_ value: String, for key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func delete(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

final class CookieStore {
    private(set) var sessdata: String = ""
    private(set) var biliJct: String = ""
    private(set) var dedeUserID: String = ""
    private(set) var dedeUserIDCkMd5: String = ""
    private(set) var buvid3: String = ""
    private(set) var buvid4: String = ""
    private(set) var biliTicket: String = ""
    private(set) var buvidFp: String = ""

    init() {
        sessdata = KeychainStore.get("SESSDATA") ?? ""
        biliJct = KeychainStore.get("bili_jct") ?? ""
        dedeUserID = KeychainStore.get("DedeUserID") ?? ""
        dedeUserIDCkMd5 = KeychainStore.get("DedeUserID__ckMd5") ?? ""
        buvid3 = KeychainStore.get("buvid3") ?? ""
        buvid4 = KeychainStore.get("buvid4") ?? ""
        biliTicket = KeychainStore.get("bili_ticket") ?? ""
        buvidFp = Self.loadOrCreateBuvidFp()
    }

    /// `buvid_fp` 是 B 站风控使用的设备指纹，形如 32 位十六进制字符串。
    /// 同一设备需要保持稳定、不同设备之间必须互不相同，因此首次启动随机生成并持久化；
    /// 不能写死一个固定值，否则所有用户共用同一指纹，反而更容易被风控命中。
    private static func loadOrCreateBuvidFp() -> String {
        if let stored = KeychainStore.get("buvid_fp"),
           stored.count == 32,
           stored.allSatisfy({ $0.isHexDigit }) {
            return stored.lowercased()
        }
        let fingerprint = (0..<16)
            .map { _ in String(format: "%02x", UInt8.random(in: UInt8.min...UInt8.max)) }
            .joined()
        KeychainStore.set(fingerprint, for: "buvid_fp")
        return fingerprint
    }

    var isLoggedIn: Bool { !sessdata.isEmpty }

    var cookieHeader: String {
        var values: [String] = []
        if !sessdata.isEmpty { values.append("SESSDATA=\(sessdata)") }
        if !biliJct.isEmpty { values.append("bili_jct=\(biliJct)") }
        if !dedeUserID.isEmpty { values.append("DedeUserID=\(dedeUserID)") }
        if !dedeUserIDCkMd5.isEmpty { values.append("DedeUserID__ckMd5=\(dedeUserIDCkMd5)") }
        if !buvid3.isEmpty { values.append("buvid3=\(buvid3)") }
        if !buvid4.isEmpty { values.append("buvid4=\(buvid4)") }
        if !biliTicket.isEmpty { values.append("bili_ticket=\(biliTicket)") }
        if !buvidFp.isEmpty { values.append("buvid_fp=\(buvidFp)") }
        return values.joined(separator: "; ")
    }

    func update(cookies: [HTTPCookie]) {
        for cookie in cookies {
            switch cookie.name {
            case "SESSDATA": sessdata = cookie.value
            case "bili_jct": biliJct = cookie.value
            case "DedeUserID": dedeUserID = cookie.value
            case "DedeUserID__ckMd5": dedeUserIDCkMd5 = cookie.value
            case "buvid3": buvid3 = cookie.value
            case "buvid4": buvid4 = cookie.value
            case "bili_ticket": biliTicket = cookie.value
            default: break
            }
        }
        save()
    }

    func update(from response: HTTPURLResponse?) {
        guard let response, let url = response.url else { return }
        var headers: [String: String] = [:]
        for (key, value) in response.allHeaderFields {
            if let key = key as? String, let value = value as? String {
                headers[key] = value
            }
        }
        var cookies = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
        if cookies.isEmpty, let raw = headers["Set-Cookie"] {
            cookies = parseSetCookie(raw, url: url)
        }
        update(cookies: cookies)
    }

    func setBuvid3(_ buvid3Value: String, buvid4 buvid4Value: String) {
        if !buvid3Value.isEmpty { buvid3 = buvid3Value }
        if !buvid4Value.isEmpty { buvid4 = buvid4Value }
        save()
    }

    func clear() {
        sessdata = ""
        biliJct = ""
        dedeUserID = ""
        dedeUserIDCkMd5 = ""
        buvid3 = ""
        buvid4 = ""
        biliTicket = ""
        ["SESSDATA", "bili_jct", "DedeUserID", "DedeUserID__ckMd5", "buvid3", "buvid4", "bili_ticket"].forEach(KeychainStore.delete)
        let storage = HTTPCookieStorage.shared
        storage.cookies?.filter { $0.domain.contains("bilibili") }.forEach(storage.deleteCookie)
    }

    private func save() {
        KeychainStore.set(sessdata, for: "SESSDATA")
        KeychainStore.set(biliJct, for: "bili_jct")
        KeychainStore.set(dedeUserID, for: "DedeUserID")
        KeychainStore.set(dedeUserIDCkMd5, for: "DedeUserID__ckMd5")
        KeychainStore.set(buvid3, for: "buvid3")
        KeychainStore.set(buvid4, for: "buvid4")
        KeychainStore.set(biliTicket, for: "bili_ticket")
    }

    private func parseSetCookie(_ raw: String, url: URL) -> [HTTPCookie] {
        raw.components(separatedBy: ",").compactMap { component in
            let parts = component.components(separatedBy: ";")
            guard let pair = parts.first?.components(separatedBy: "="),
                  pair.count >= 2 else { return nil }
            let name = pair[0].trimmingCharacters(in: .whitespaces)
            let value = pair.dropFirst().joined(separator: "=").trimmingCharacters(in: .whitespaces)
            return HTTPCookie(properties: [
                .name: name,
                .value: value,
                .domain: ".bilibili.com",
                .path: "/",
                .secure: "TRUE",
                .originURL: url
            ])
        }
    }
}

extension Notification.Name {
    static let accountDidChange = Notification.Name("DidiDada.accountDidChange")
}
