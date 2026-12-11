import Foundation
import CryptoKit
import Alamofire
import RxSwift

private extension CharacterSet {
    static let wbiAllowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
}

enum WBISigner {
    private static let mixinKeyEncTab: [Int] = [
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43, 5, 49,
        33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13, 37, 48, 7, 16, 24, 55, 40,
        61, 26, 17, 0, 1, 60, 51, 30, 4, 22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11,
        36, 20, 34, 44, 52
    ]

    static func sign(query: [String: String], imgKey: String, subKey: String) -> String? {
        guard imgKey.count == 32, subKey.count == 32 else { return nil }
        let raw = Array((imgKey + subKey).utf8)
        guard raw.count >= 64 else { return nil }
        let mixin = String(decoding: mixinKeyEncTab.prefix(32).map { raw[$0] }, as: UTF8.self)

        var params = query
        params.removeValue(forKey: "w_rid")
        params["wts"] = String(Int(Date().timeIntervalSince1970))

        let encoded = params.sorted { $0.key < $1.key }.map { key, value -> String in
            let filtered = value.filter { !"!'()*".contains($0) }
            let keyEncoded = key.addingPercentEncoding(withAllowedCharacters: .wbiAllowed) ?? key
            let valueEncoded = filtered.addingPercentEncoding(withAllowedCharacters: .wbiAllowed) ?? filtered
            return "\(keyEncoded)=\(valueEncoded)"
        }.joined(separator: "&")

        let digest = Insecure.MD5.hash(data: Data((encoded + mixin).utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        return encoded + "&w_rid=" + digest
    }
}

final class WBIKeyStore {
    private let lock = NSLock()
    private var cached: (img: String, sub: String, date: Date)?

    func keys(using session: Session, headers: HTTPHeaders) -> Single<(String, String)> {
        lock.lock()
        if let cached, Date().timeIntervalSince(cached.date) < 3600 {
            lock.unlock()
            return .just((cached.img, cached.sub))
        }
        lock.unlock()

        return Single.create { [weak self] observer in
            let request = session.request("https://api.bilibili.com/x/web-interface/nav", headers: headers)
                .responseData { response in
                    switch response.result {
                    case .success(let data):
                        do {
                            let envelope = try JSONDecoder().decode(BiliResponse<WBIKeysDataDTO>.self, from: data)
                            guard let image = envelope.data?.wbiImg?.imgURL,
                                  let sub = envelope.data?.wbiImg?.subURL else {
                                observer(.failure(BiliError.noData))
                                return
                            }
                            let imageKey = ((image as NSString).lastPathComponent as NSString).deletingPathExtension
                            let subKey = ((sub as NSString).lastPathComponent as NSString).deletingPathExtension
                            self?.lock.lock()
                            self?.cached = (imageKey, subKey, Date())
                            self?.lock.unlock()
                            observer(.success((imageKey, subKey)))
                        } catch {
                            observer(.failure(BiliError.decoding(error)))
                        }
                    case .failure(let error):
                        observer(.failure(BiliError.network(error)))
                    }
                }
            return Disposables.create { request.cancel() }
        }
    }

    func invalidate() {
        lock.lock()
        cached = nil
        lock.unlock()
    }
}
