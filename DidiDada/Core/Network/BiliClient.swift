import Foundation
import Alamofire
import RxSwift
import RxAlamofire

final class BiliClient {
    let session: Session
    let cookieStore: CookieStore
    private let keyStore = WBIKeyStore()

    init(cookieStore: CookieStore) {
        self.cookieStore = cookieStore
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.httpCookieStorage = HTTPCookieStorage.shared
        configuration.httpCookieAcceptPolicy = .always
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = Session(configuration: configuration)
    }

    // MARK: - Read

    func request<T: Decodable>(_ endpoint: BiliEndpoint) -> Single<T> {
        requestOnce(endpoint, retried: false)
    }

    private func requestOnce<T: Decodable>(_ endpoint: BiliEndpoint, retried: Bool) -> Single<T> {
        queryString(for: endpoint).flatMap { [weak self] query -> Single<T> in
            guard let self else { return .error(BiliError.unknown) }
            let url = endpoint.baseURL + endpoint.path + (query.isEmpty ? "" : "?" + query)
            let started = CFAbsoluteTimeGetCurrent()
            AppLog.debug("➡️ \(endpoint.method.rawValue) \(endpoint.path)")
            return self.session.rx.responseData(endpoint.method, url, headers: self.headers(for: endpoint))
                .asSingle()
                .flatMap { response, data -> Single<T> in
                    let elapsed = Int((CFAbsoluteTimeGetCurrent() - started) * 1000)
                    if response.statusCode == 412 {
                        AppLog.error("❌ \(endpoint.path) HTTP 412 \(elapsed)ms")
                        return .error(BiliError.riskControl)
                    }
                    if response.statusCode >= 400 {
                        AppLog.error("❌ \(endpoint.path) HTTP \(response.statusCode) \(elapsed)ms")
                        return .error(BiliError.http(response.statusCode))
                    }
                    do {
                        let envelope = try JSONDecoder().decode(BiliResponse<T>.self, from: data)
                        AppLog.debug("✅ \(endpoint.path) HTTP \(response.statusCode) code=\(envelope.code) \(elapsed)ms")
                        if envelope.code != 0 {
                            if envelope.code == -352 && !retried {
                                self.keyStore.invalidate()
                                return self.requestOnce(endpoint, retried: true)
                            }
                            return .error(BiliError.api(code: envelope.code, message: envelope.message ?? ""))
                        }
                        guard let value = envelope.data else {
                            return .error(BiliError.noData)
                        }
                        return .just(value)
                    } catch {
                        let body = String(data: data.prefix(300), encoding: .utf8) ?? ""
                        AppLog.error("❌ \(endpoint.path) decode failed: \(error) body=\(body)")
                        return .error(BiliError.decoding(error))
                    }
                }
                .catch { error in
                    if let biliError = error as? BiliError {
                        AppLog.error("❌ \(endpoint.path) \(biliError.errorDescription ?? "unknown")")
                        return Single.error(biliError)
                    }
                    AppLog.error("❌ \(endpoint.path) network: \(error)")
                    return .error(BiliError.network(error))
                }
        }
    }

    func requestJSON(_ endpoint: BiliEndpoint) -> Single<Any> {
        queryString(for: endpoint).flatMap { [weak self] query -> Single<Any> in
            guard let self else { return .error(BiliError.unknown) }
            let url = endpoint.baseURL + endpoint.path + (query.isEmpty ? "" : "?" + query)
            let started = CFAbsoluteTimeGetCurrent()
            AppLog.debug("➡️ \(endpoint.method.rawValue) \(endpoint.path) (JSON)")
            return self.session.rx.responseData(endpoint.method, url, headers: self.headers(for: endpoint))
                .asSingle()
                .flatMap { response, data -> Single<Any> in
                    AppLog.debug("✅ \(endpoint.path) HTTP \(response.statusCode) \(Int((CFAbsoluteTimeGetCurrent() - started) * 1000))ms (JSON)")
                    if response.statusCode == 412 { return .error(BiliError.riskControl) }
                    if response.statusCode >= 400 { return .error(BiliError.http(response.statusCode)) }
                    guard let object = try? JSONSerialization.jsonObject(with: data) else {
                        return .error(BiliError.noData)
                    }
                    if let dictionary = object as? [String: Any],
                       let code = dictionary["code"] as? Int,
                       code != 0 {
                        return .error(BiliError.api(code: code, message: dictionary["message"] as? String ?? ""))
                    }
                    if let dictionary = object as? [String: Any],
                       let data = dictionary["data"] {
                        return .just(data)
                    }
                    return .just(object)
                }
                .catch { error in
                    if let biliError = error as? BiliError { return Single.error(biliError) }
                    return .error(BiliError.network(error))
                }
        }
    }

    // MARK: - Actions

    func post(path: String, parameters: [String: Any], referer: String) -> Single<Void> {
        post(url: "https://api.bilibili.com" + path, parameters: parameters, referer: referer)
    }

    func post(url: String, parameters: [String: Any], referer: String) -> Single<Void> {
        var params = parameters
        if !cookieStore.biliJct.isEmpty {
            params["csrf"] = cookieStore.biliJct
        }
        let started = CFAbsoluteTimeGetCurrent()
        AppLog.debug("➡️ POST \(url)")
        var headers = defaultHeaders(referer: referer)
        if url.contains("api.vc.bilibili.com") {
            headers["User-Agent"] = "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
            headers["Origin"] = "https://message.bilibili.com"
        }
        if !cookieStore.cookieHeader.isEmpty {
            headers.add(name: "Cookie", value: cookieStore.cookieHeader)
        }
        return session.rx.responseData(.post, url, parameters: params, encoding: URLEncoding.httpBody, headers: headers)
            .asSingle()
            .flatMap { response, data -> Single<Void> in
                let elapsed = Int((CFAbsoluteTimeGetCurrent() - started) * 1000)
                if response.statusCode == 412 { return .error(BiliError.riskControl) }
                if response.statusCode >= 400 { return .error(BiliError.http(response.statusCode)) }
                guard let dictionary = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    return .error(BiliError.noData)
                }
                let code = dictionary["code"] as? Int ?? -1
                AppLog.debug("✅ POST \(url) HTTP \(response.statusCode) code=\(code) \(elapsed)ms")
                if code == 0 { return .just(()) }
                return .error(BiliError.api(code: code, message: dictionary["message"] as? String ?? ""))
            }
            .catch { error in
                if let biliError = error as? BiliError { return Single.error(biliError) }
                return .error(BiliError.network(error))
            }
    }

    func like(bvid: String, like: Bool) -> Single<Void> {
        post(path: "/x/web-interface/archive/like",
             parameters: ["bvid": bvid, "like": like ? 1 : 2],
             referer: "https://www.bilibili.com/video/\(bvid)/")
    }

    func coin(bvid: String, count: Int, selectLike: Bool) -> Single<Void> {
        post(path: "/x/web-interface/coin/add",
             parameters: ["bvid": bvid, "multiply": count, "select_like": selectLike ? 1 : 0],
             referer: "https://www.bilibili.com/video/\(bvid)/")
    }

    func follow(mid: Int64, follow: Bool) -> Single<Void> {
        post(path: "/x/relation/modify",
             parameters: ["fid": mid, "act": follow ? 1 : 2, "re_src": 11],
             referer: "https://space.bilibili.com/\(mid)/")
    }

    func sendComment(oid: String, type: Int, message: String, root: Int64 = 0, parent: Int64 = 0) -> Single<Void> {
        post(path: "/x/v2/reply/add",
             parameters: [
                "oid": oid,
                "type": type,
                "message": message,
                "root": root == 0 ? "" : String(root),
                "parent": parent == 0 ? "" : String(parent)
             ],
             referer: "https://www.bilibili.com/")
    }

    func getJSON(url: String, referer: String) -> Single<[String: Any]> {
        var headers = defaultHeaders(referer: referer)
        headers["User-Agent"] = "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        if url.contains("api.vc.bilibili.com") {
            headers["Origin"] = "https://message.bilibili.com"
        }
        if !cookieStore.cookieHeader.isEmpty {
            headers.add(name: "Cookie", value: cookieStore.cookieHeader)
        }
        let started = CFAbsoluteTimeGetCurrent()
        AppLog.debug("➡️ GET \(url)")
        return session.rx.responseData(.get, url, headers: headers)
            .asSingle()
            .map { response, data -> [String: Any] in
                AppLog.debug("✅ GET \(url) HTTP \(response.statusCode) \(Int((CFAbsoluteTimeGetCurrent() - started) * 1000))ms")
                guard response.statusCode < 400 else {
                    throw BiliError.http(response.statusCode)
                }
                guard let dictionary = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw BiliError.noData
                }
                if let code = dictionary["code"] as? Int, code != 0 {
                    AppLog.error("❌ GET \(url) code=\(code) message=\(dictionary["message"] as? String ?? "")")
                    throw BiliError.api(code: code, message: dictionary["message"] as? String ?? "")
                }
                return dictionary
            }
            .catch { error in
                if let biliError = error as? BiliError { return Single.error(biliError) }
                AppLog.error("❌ GET \(url) network: \(error)")
                return Single.error(BiliError.network(error))
            }
    }

    func getData(url: String, referer: String) -> Single<Data> {
        var headers = defaultHeaders(referer: referer)
        if !cookieStore.cookieHeader.isEmpty {
            headers.add(name: "Cookie", value: cookieStore.cookieHeader)
        }
        let started = CFAbsoluteTimeGetCurrent()
        AppLog.debug("➡️ GET \(url)")
        return session.rx.responseData(.get, url, headers: headers)
            .asSingle()
            .map { response, data -> Data in
                AppLog.debug("✅ GET \(url) HTTP \(response.statusCode) \(Int((CFAbsoluteTimeGetCurrent() - started) * 1000))ms")
                guard response.statusCode < 400 else { throw BiliError.http(response.statusCode) }
                return data
            }
            .catch { error in
                if let biliError = error as? BiliError { return Single.error(biliError) }
                return Single.error(BiliError.network(error))
            }
    }

    func ensureBuvid() {
        guard cookieStore.buvid3.isEmpty else { return }
        let headers = defaultHeaders(referer: "https://www.bilibili.com/")
        session.rx.responseData(.get, "https://api.bilibili.com/x/frontend/finger/spi", headers: headers)
            .asSingle()
            .subscribe(onSuccess: { [weak self] _, data in
                guard let dictionary = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let payload = dictionary["data"] as? [String: Any] else { return }
                let b3 = payload["b_3"] as? String ?? ""
                let b4 = payload["b_4"] as? String ?? ""
                self?.cookieStore.setBuvid3(b3, buvid4: b4)
            })
            .disposed(by: disposeBag)
    }

    // MARK: - Helpers

    private let disposeBag = DisposeBag()

    private func defaultHeaders(referer: String) -> HTTPHeaders {
        [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0 Mobile/15E148 Safari/604.1",
            "Referer": referer,
            "Origin": "https://www.bilibili.com",
            "Accept": "application/json, text/plain, */*"
        ]
    }

    private func headers(for endpoint: BiliEndpoint) -> HTTPHeaders {
        var headers = defaultHeaders(referer: endpoint.referer)
        headers["User-Agent"] = endpoint.userAgent
        if endpoint.isSpaceEndpoint {
            headers["Origin"] = "https://space.bilibili.com"
        }
        if !cookieStore.cookieHeader.isEmpty {
            headers.add(name: "Cookie", value: cookieStore.cookieHeader)
        }
        return headers
    }

    private func queryString(for endpoint: BiliEndpoint) -> Single<String> {
        let query = endpoint.query
        guard endpoint.requiresWBI else {
            return .just(encode(query))
        }
        return keyStore.keys(using: session, headers: headers(for: endpoint))
            .map { keys in
                WBISigner.sign(query: query, imgKey: keys.0, subKey: keys.1) ?? self.encode(query)
            }
    }

    private func encode(_ query: [String: String]) -> String {
        query.map { key, value in
            let encodedValue = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
            return "\(key)=\(encodedValue)"
        }.joined(separator: "&")
    }
}
