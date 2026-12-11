import Foundation

enum BiliError: Error, LocalizedError {
    case network(Error)
    case http(Int)
    case api(code: Int, message: String)
    case decoding(Error)
    case noData
    case unauthorized
    case riskControl
    case cancelled
    case unknown

    var errorDescription: String? {
        switch self {
        case .network:
            return "网络连接失败，请检查网络后重试"
        case .http(let code):
            return "服务器返回错误（HTTP \(code)）"
        case .api(let code, let message):
            if message.isEmpty {
                return "请求失败（\(code)）"
            }
            return message
        case .decoding:
            return "数据解析失败"
        case .noData:
            return "没有获取到数据"
        case .unauthorized:
            return "请先登录"
        case .riskControl:
            return "请求被风控拦截，请稍后再试"
        case .cancelled:
            return "请求已取消"
        case .unknown:
            return "发生了未知错误"
        }
    }

    var isUnauthorized: Bool {
        if case .unauthorized = self { return true }
        if case .api(let code, _) = self { return code == -101 }
        return false
    }

    var isRiskControl: Bool {
        if case .riskControl = self { return true }
        if case .api(let code, _) = self { return code == -412 || code == -352 }
        return false
    }

    static func make(code: Int, message: String?) -> BiliError {
        switch code {
        case -101:
            return .unauthorized
        case -412, -352:
            return .riskControl
        default:
            return .api(code: code, message: message ?? "")
        }
    }
}
