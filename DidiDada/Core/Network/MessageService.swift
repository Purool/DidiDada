import Foundation
import RxSwift

struct MessageSession: Hashable, Identifiable {
    let talkerID: Int64
    let sessionType: Int
    var name: String
    var avatarURL: URL?
    let lastText: String
    let unreadCount: Int
    let timestamp: Int
    let isSystem: Bool

    var id: Int64 { talkerID }
}

struct ChatMessage: Hashable, Identifiable {
    let id: String
    let senderUID: Int64
    let text: String
    let timestamp: Int
    let isMine: Bool
}

final class MessageService {
    private let client: BiliClient

    init(client: BiliClient = AppContext.shared.client) {
        self.client = client
    }

    func sessions() -> Single<[MessageSession]> {
        let url = "https://api.vc.bilibili.com/session_svr/v1/session_svr/get_sessions?session_type=4&group_fold=0&unfollow_fold=0&sort_rule=2&size=50&build=0&mobi_app=web"
        return client.getJSON(url: url, referer: "https://message.bilibili.com/")
            .map { dictionary in
                guard let data = dictionary["data"] as? [String: Any],
                      let list = data["session_list"] as? [[String: Any]] else { return [] }
                return list.compactMap { item in
                    guard let talker = (item["talker_id"] as? NSNumber)?.int64Value, talker > 0 else { return nil }
                    let account = item["account_info"] as? [String: Any]
                    let systemType = (item["system_msg_type"] as? NSNumber)?.intValue ?? 0
                    let name = account?["name"] as? String ?? (systemType != 0 ? "系统消息" : "用户 \(talker)")
                    let avatar = account?["pic_url"] as? String
                    let last = item["last_msg"] as? [String: Any]
                    return MessageSession(
                        talkerID: talker,
                        sessionType: (item["session_type"] as? NSNumber)?.intValue ?? 1,
                        name: name,
                        avatarURL: VideoMapper.url(from: avatar),
                        lastText: Self.displayText(from: last),
                        unreadCount: (item["unread_count"] as? NSNumber)?.intValue ?? 0,
                        timestamp: (last?["timestamp"] as? NSNumber)?.intValue ?? 0,
                        isSystem: systemType != 0
                    )
                }
            }
    }

    func messages(talkerID: Int64) -> Single<[ChatMessage]> {
        let url = "https://api.vc.bilibili.com/svr_sync/v1/svr_sync/fetch_session_msgs?talker_id=\(talkerID)&session_type=1&size=50&sender_device_id=1&build=0&mobi_app=web"
        let myMid = Int64(AppContext.shared.cookieStore.dedeUserID) ?? 0
        return client.getJSON(url: url, referer: "https://message.bilibili.com/")
            .map { dictionary in
                guard let data = dictionary["data"] as? [String: Any],
                      let list = data["messages"] as? [[String: Any]] else { return [] }
                let messages: [ChatMessage] = list.compactMap { item in
                    let sender = (item["sender_uid"] as? NSNumber)?.int64Value ?? 0
                    let type = (item["msg_type"] as? NSNumber)?.intValue ?? 1
                    let key = (item["msg_key"] as? NSNumber)?.stringValue ?? "\(sender)-\(item["msg_seqno"] ?? 0)"
                    return ChatMessage(
                        id: key,
                        senderUID: sender,
                        text: Self.displayText(from: item, msgType: type),
                        timestamp: (item["timestamp"] as? NSNumber)?.intValue ?? 0,
                        isMine: sender == myMid
                    )
                }
                return messages.sorted { $0.timestamp < $1.timestamp }
            }
    }

    func send(talkerID: Int64, text: String) -> Single<Void> {
        let sender = Int64(AppContext.shared.cookieStore.dedeUserID) ?? 0
        let contentData = try? JSONSerialization.data(withJSONObject: ["content": text])
        let content = contentData.flatMap { String(data: $0, encoding: .utf8) } ?? "{\"content\":\"\(text)\"}"
        let parameters: [String: Any] = [
            "msg[sender_uid]": sender,
            "msg[receiver_id]": talkerID,
            "msg[receiver_type]": 1,
            "msg[msg_type]": 1,
            "msg[msg_status]": 0,
            "msg[dev_id]": UUID().uuidString,
            "msg[timestamp]": Int(Date().timeIntervalSince1970),
            "msg[new_face_version]": 1,
            "msg[content]": content,
            "csrf_token": AppContext.shared.cookieStore.biliJct,
            "build": 0,
            "mobi_app": "web"
        ]
        return client.post(
            url: "https://api.vc.bilibili.com/web_im/v1/web_im/send_msg",
            parameters: parameters,
            referer: "https://message.bilibili.com/"
        )
    }

    func userCard(mid: Int64) -> Single<(String, URL?)> {
        client.getJSON(url: "https://api.bilibili.com/x/web-interface/card?mid=\(mid)", referer: "https://message.bilibili.com/")
            .map { dictionary in
                guard let data = dictionary["data"] as? [String: Any],
                      let card = data["card"] as? [String: Any] else {
                    throw BiliError.noData
                }
                return (card["name"] as? String ?? "用户 \(mid)", VideoMapper.url(from: card["face"] as? String))
            }
    }

    private static func displayText(from last: [String: Any]?) -> String {
        guard let last else { return "" }
        let type = (last["msg_type"] as? NSNumber)?.intValue ?? 1
        return displayText(from: last, msgType: type)
    }

    private static func displayText(from item: [String: Any], msgType: Int) -> String {
        switch msgType {
        case 2: return "[图片]"
        case 5: return "[消息已撤回]"
        case 11: return "[视频]"
        default:
            guard let raw = item["content"] as? String else { return "[消息]" }
            guard let data = raw.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return raw
            }
            if let text = object["content"] as? String { return text }
            if let title = object["title"] as? String { return title }
            if let text = object["text"] as? String { return text }
            if object["url"] != nil { return "[图片]" }
            return "[消息]"
        }
    }
}
