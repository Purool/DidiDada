import Foundation
import Alamofire
import RxSwift

struct QRLoginCode {
    let url: URL
    let key: String
}

enum QRLoginStatus {
    case waiting
    case scanned
    case expired
    case success
    case failure(String)
}

final class LoginService {
    private let session: Session
    private let cookieStore: CookieStore

    init(session: Session, cookieStore: CookieStore) {
        self.session = session
        self.cookieStore = cookieStore
    }

    func generate() -> Single<QRLoginCode> {
        let headers: HTTPHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0 Mobile/15E148 Safari/604.1",
            "Referer": "https://www.bilibili.com/"
        ]
        return Single.create { [weak self] observer in
            guard let self else {
                observer(.failure(BiliError.unknown))
                return Disposables.create()
            }
            let request = self.session.request("https://passport.bilibili.com/x/passport-login/web/qrcode/generate", headers: headers)
                .responseData { response in
                    switch response.result {
                    case .success(let data):
                        do {
                            let envelope = try JSONDecoder().decode(BiliResponse<LoginQRCodeDataDTO>.self, from: data)
                            guard envelope.code == 0,
                                  let value = envelope.data,
                                  let rawURL = value.url?.replacingOccurrences(of: "\\u0026", with: "&"),
                                  let url = URL(string: rawURL),
                                  let key = value.qrcodeKey else {
                                observer(.failure(BiliError.make(code: envelope.code, message: envelope.message)))
                                return
                            }
                            observer(.success(QRLoginCode(url: url, key: key)))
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

    func poll(key: String) -> Single<QRLoginStatus> {
        let headers: HTTPHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0 Mobile/15E148 Safari/604.1",
            "Referer": "https://www.bilibili.com/"
        ]
        let url = "https://passport.bilibili.com/x/passport-login/web/qrcode/poll?qrcode_key=\(key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? key)"
        return Single.create { [weak self] observer in
            guard let self else {
                observer(.failure(BiliError.unknown))
                return Disposables.create()
            }
            let request = self.session.request(url, headers: headers).responseData { response in
                switch response.result {
                case .success(let data):
                    do {
                        let envelope = try JSONDecoder().decode(BiliResponse<LoginQRPollDataDTO>.self, from: data)
                        if envelope.code != 0 {
                            observer(.success(.failure(envelope.message ?? "登录失败")))
                            return
                        }
                        guard let payload = envelope.data else {
                            observer(.success(.failure("登录返回为空")))
                            return
                        }
                        switch payload.code {
                        case 86101:
                            observer(.success(.waiting))
                        case 86090:
                            observer(.success(.scanned))
                        case 86038:
                            observer(.success(.expired))
                        case 0:
                            self.cookieStore.update(from: response.response)
                            observer(.success(.success))
                        default:
                            observer(.success(.failure(payload.message ?? "登录失败")))
                        }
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
}
