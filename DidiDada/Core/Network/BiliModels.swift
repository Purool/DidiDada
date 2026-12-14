import Foundation

// MARK: - Flexible decoding

@propertyWrapper
struct FlexibleInt: Decodable, Hashable {
    var wrappedValue: Int

    init(wrappedValue: Int = 0) {
        self.wrappedValue = wrappedValue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Int.self) {
            wrappedValue = value
        } else if let value = try? container.decode(String.self) {
            wrappedValue = Int(value) ?? 0
        } else if let value = try? container.decode(Double.self) {
            wrappedValue = Int(value)
        } else {
            wrappedValue = 0
        }
    }
}

@propertyWrapper
struct FlexibleString: Decodable, Hashable {
    var wrappedValue: String

    init(wrappedValue: String = "") {
        self.wrappedValue = wrappedValue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(String.self) {
            wrappedValue = value
        } else if let value = try? container.decode(Int.self) {
            wrappedValue = String(value)
        } else if let value = try? container.decode(Double.self) {
            wrappedValue = String(value)
        } else {
            wrappedValue = ""
        }
    }
}

// MARK: - Envelope

struct BiliResponse<T: Decodable>: Decodable {
    @FlexibleInt var code: Int
    let message: String?
    let data: T?
}

// MARK: - Domain

struct VideoItem: Hashable, Identifiable {
    let bvid: String
    let title: String
    let coverURL: URL?
    let upName: String
    let viewCount: Int
    let danmakuCount: Int
    let duration: String
    let pubdate: Int
    let rank: Int?

    var id: String { bvid.isEmpty ? "\(title)-\(upName)" : bvid }

    init(
        bvid: String,
        title: String,
        coverURL: URL?,
        upName: String,
        viewCount: Int,
        danmakuCount: Int,
        duration: String = "",
        pubdate: Int = 0,
        rank: Int? = nil
    ) {
        self.bvid = bvid
        self.title = title
        self.coverURL = coverURL
        self.upName = upName
        self.viewCount = viewCount
        self.danmakuCount = danmakuCount
        self.duration = duration
        self.pubdate = pubdate
        self.rank = rank
    }
}

struct UserItem: Hashable, Identifiable {
    let mid: Int64
    let name: String
    let faceURL: URL?
    let fans: Int
    let videoCount: Int
    let sign: String

    var id: Int64 { mid }
}

struct CommentItem: Hashable, Identifiable {
    let rpid: Int64
    let name: String
    let avatarURL: URL?
    let message: String
    let like: Int
    let ctime: Int
    let location: String

    var id: Int64 { rpid }
}

struct UserProfile: Hashable {
    let mid: Int64
    let name: String
    let faceURL: URL?
    let sign: String
    let level: Int
    let fans: Int
    let following: Int
    let coins: Double
    let isFollowed: Bool
    let vipText: String
    let officialTitle: String
}

struct VideoPage: Hashable {
    let cid: Int64
    let page: Int
    let part: String
    let duration: Int
}

struct VideoDetail: Hashable {
    let bvid: String
    let title: String
    let coverURL: URL?
    let desc: String
    let ownerName: String
    let ownerFaceURL: URL?
    let ownerMid: Int64
    let viewCount: Int
    let danmakuCount: Int
    let likeCount: Int
    let coinCount: Int
    let favoriteCount: Int
    let shareCount: Int
    let pubdate: Int
    let duration: Int
    let pages: [VideoPage]
    var seasonTitle: String = ""
    var seasonVideos: [VideoItem] = []

    var firstCID: Int64? { pages.first?.cid }
    var firstPage: VideoPage? { pages.first }
}

struct DynamicItem: Hashable, Identifiable {
    let id: String
    let author: String
    let avatarURL: URL?
    let timeText: String
    let text: String
    let imageURLs: [URL]
    let video: VideoItem?
    let typeName: String
}

// MARK: - Home / video DTOs

struct HomeCursor: Hashable {
    var freshIdx: Int = 0
    var freshIdx1h: Int = 0
    var seoInfo: String = ""
}

struct RecommendDataDTO: Decodable {
    let item: [RecommendItemDTO]?
}

struct RecommendItemDTO: Decodable {
    let bvid: String?
    let title: String?
    let pic: String?
    let owner: OwnerDTO?
    let stat: StatDTO?
    let duration: FlexibleInt?
    let pubdate: FlexibleInt?
}

struct OwnerDTO: Decodable {
    let mid: FlexibleInt?
    let name: String?
    let face: String?
}

struct StatDTO: Decodable {
    let view: FlexibleInt?
    let danmaku: FlexibleInt?
    let like: FlexibleInt?
    let reply: FlexibleInt?
    let favorite: FlexibleInt?
    let coin: FlexibleInt?
    let share: FlexibleInt?
}

struct RankingDataDTO: Decodable {
    let list: [RankingItemDTO]?
}

struct RankingItemDTO: Decodable {
    let bvid: String?
    let title: String?
    let pic: String?
    let owner: OwnerDTO?
    let stat: StatDTO?
    let duration: FlexibleInt?
    let pubdate: FlexibleInt?
}

struct SearchDataDTO: Decodable {
    let result: [SearchResultDTO]?
}

struct SearchResultDTO: Decodable {
    // video
    let bvid: String?
    let title: String?
    let pic: String?
    let author: String?
    let play: FlexibleInt?
    let videoReview: FlexibleInt?
    let duration: FlexibleString?
    let pubdate: FlexibleInt?
    // user
    let mid: FlexibleInt?
    let uname: String?
    let upic: String?
    let fans: FlexibleInt?
    let videos: FlexibleInt?
    let usign: String?
    // bangumi
    let seasonID: FlexibleInt?
    let mediaID: FlexibleInt?
    let orgTitle: String?
    let areas: String?
    let styles: String?
    let desc: String?
    let cover: String?
    let mediaScore: MediaScoreDTO?
    let eps: [SearchBangumiEpDTO]?
    // article
    let articleID: FlexibleInt?
    let imageUrls: [String]?
    let categoryName: String?
    let view: FlexibleInt?
    let like: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case bvid, title, pic, author, play
        case videoReview = "video_review"
        case duration, pubdate
        case mid, uname, upic, fans, videos, usign
        case seasonID = "season_id"
        case mediaID = "media_id"
        case orgTitle = "org_title"
        case areas, styles, desc, cover
        case mediaScore = "media_score"
        case eps
        case articleID = "id"
        case imageUrls = "image_urls"
        case categoryName = "category_name"
        case view, like
    }
}

// MARK: - Video detail DTOs

struct VideoDetailDataDTO: Decodable {
    let bvid: String?
    let title: String?
    let pic: String?
    let desc: String?
    let pubdate: FlexibleInt?
    let duration: FlexibleInt?
    let owner: OwnerDTO?
    let stat: StatDTO?
    let pages: [PageDTO]?
    let ugcSeason: UGCSeasonDTO?

    enum CodingKeys: String, CodingKey {
        case bvid, title, pic, desc, pubdate, duration, owner, stat, pages
        case ugcSeason = "ugc_season"
    }
}

struct UGCSeasonDTO: Decodable {
    let id: FlexibleInt?
    let title: String?
    let sections: [UGCSeasonSectionDTO]?
}

struct UGCSeasonSectionDTO: Decodable {
    let title: String?
    let episodes: [UGCSeasonEpisodeDTO]?
}

struct UGCSeasonEpisodeDTO: Decodable {
    let aid: FlexibleInt?
    let bvid: String?
    let cid: FlexibleInt?
    let title: String?
    let arc: UGCSeasonArcDTO?
}

struct UGCSeasonArcDTO: Decodable {
    let bvid: String?
    let title: String?
    let pic: String?
    let duration: FlexibleInt?
    let stat: StatDTO?
}

struct PageDTO: Decodable {
    let cid: FlexibleInt?
    let page: FlexibleInt?
    let part: String?
    let duration: FlexibleInt?
}

struct PlayURLDataDTO: Decodable {
    let durl: [DurlDTO]?
    let dash: DashDTO?
}

struct DurlDTO: Decodable {
    let order: FlexibleInt?
    let length: FlexibleInt?
    let url: String?
}

struct DashDTO: Decodable {
    let video: [DashTrackDTO]?
    let audio: [DashTrackDTO]?
}

struct DashTrackDTO: Decodable {
    let id: FlexibleInt?
    let baseURL: String?
    let bandwidth: FlexibleInt?
    let codecid: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case id, bandwidth, codecid
        case baseURL = "baseUrl"
    }
}

// MARK: - Comments

struct ReplyDataDTO: Decodable {
    let replies: [ReplyDTO]?
    let upper: ReplyUpperDTO?
}

struct ReplyUpperDTO: Decodable {
    let top: ReplyDTO?
}

struct ReplyDTO: Decodable {
    let rpid: FlexibleInt?
    let oid: FlexibleInt?
    let like: FlexibleInt?
    let ctime: FlexibleInt?
    let member: ReplyMemberDTO?
    let content: ReplyContentDTO?
    let replyControl: ReplyControlDTO?

    enum CodingKeys: String, CodingKey {
        case rpid, oid, like, ctime, member, content
        case replyControl = "reply_control"
    }
}

struct ReplyMemberDTO: Decodable {
    let mid: FlexibleString?
    let uname: String?
    let avatar: String?
}

struct ReplyContentDTO: Decodable {
    let message: String?
}

struct ReplyControlDTO: Decodable {
    let location: String?
}

// MARK: - User

struct UserCardDataDTO: Decodable {
    let card: UserCardDTO?
}

struct UserCardDTO: Decodable {
    let mid: String?
    let name: String?
    let face: String?
    let sign: String?
    let fans: FlexibleInt?
    let attention: FlexibleInt?
    let levelInfo: LevelInfoDTO?
    let vip: VIPDTO?
    let officialVerify: OfficialDTO?

    enum CodingKeys: String, CodingKey {
        case mid, name, face, sign, fans, attention, vip
        case levelInfo = "level_info"
        case officialVerify = "official_verify"
    }
}

struct UserInfoDataDTO: Decodable {
    let mid: FlexibleInt?
    let name: String?
    let face: String?
    let sign: String?
    let level: FlexibleInt?
    let coins: Double?
    let vip: VIPDTO?
    let official: OfficialDTO?
}

struct VIPDTO: Decodable {
    let label: VIPLabelDTO?
}

struct VIPLabelDTO: Decodable {
    let text: String?
}

struct OfficialDTO: Decodable {
    let title: String?
    let desc: String?
    let role: FlexibleInt?
    let type: FlexibleInt?
}

struct RelationStatDTO: Decodable {
    let following: FlexibleInt?
    let follower: FlexibleInt?
}

struct RelationDTO: Decodable {
    let attribute: FlexibleInt?
}

struct SpaceArcDataDTO: Decodable {
    let list: SpaceArcListDTO?
}

struct SpaceArcListDTO: Decodable {
    let vlist: [RecommendItemDTO]?
}

// MARK: - Login / WBI

struct LoginQRCodeDataDTO: Decodable {
    let url: String?
    let qrcodeKey: String?

    enum CodingKeys: String, CodingKey {
        case url
        case qrcodeKey = "qrcode_key"
    }
}

struct LoginQRPollDataDTO: Decodable {
    @FlexibleInt var code: Int
    let message: String?
    let refreshToken: String?
    let timestamp: FlexibleInt?
    let url: String?

    enum CodingKeys: String, CodingKey {
        case code, message
        case refreshToken = "refresh_token"
        case timestamp, url
    }
}

struct WBIKeysDataDTO: Decodable {
    let wbiImg: WBIImageDTO?

    enum CodingKeys: String, CodingKey {
        case wbiImg = "wbi_img"
    }
}

struct WBIImageDTO: Decodable {
    let imgURL: String?
    let subURL: String?

    enum CodingKeys: String, CodingKey {
        case imgURL = "img_url"
        case subURL = "sub_url"
    }
}

struct NavDataDTO: Decodable {
    let isLogin: Bool?
    let mid: FlexibleInt?
    let uname: String?
    let face: String?
    let coins: Double?
    let levelInfo: LevelInfoDTO?
    let vip: VIPDTO?
    let wbiImg: WBIImageDTO?

    enum CodingKeys: String, CodingKey {
        case isLogin, mid, uname, face, coins, vip
        case levelInfo = "level_info"
        case wbiImg = "wbi_img"
    }
}

struct LevelInfoDTO: Decodable {
    let currentLevel: FlexibleInt?
    let currentExp: FlexibleInt?
    let nextExp: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case currentLevel = "current_level"
        case currentExp = "current_exp"
        case nextExp = "next_exp"
    }
}

// MARK: - DTO mapping

struct MediaScoreDTO: Decodable {
    let score: Double?
    let userCount: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case score
        case userCount = "user_count"
    }
}

struct SearchBangumiEpDTO: Decodable {
    let id: FlexibleInt?
    let cover: String?
    let title: String?
    let indexTitle: String?
    let longTitle: String?

    enum CodingKeys: String, CodingKey {
        case id, cover, title
        case indexTitle = "index_title"
        case longTitle = "long_title"
    }
}

enum VideoMapper {
    static func url(from string: String?) -> URL? {
        guard var value = string, !value.isEmpty else { return nil }
        if value.hasPrefix("//") {
            value = "https:" + value
        }
        value = value.replacingOccurrences(of: "http://", with: "https://")
        return URL(string: value)
    }

    static func video(from item: RecommendItemDTO, rank: Int? = nil) -> VideoItem? {
        guard let bvid = item.bvid, !bvid.isEmpty else { return nil }
        return VideoItem(
            bvid: bvid,
            title: item.title ?? "加载失败",
            coverURL: url(from: item.pic),
            upName: item.owner?.name ?? "未知 UP 主",
            viewCount: item.stat?.view?.wrappedValue ?? 0,
            danmakuCount: item.stat?.danmaku?.wrappedValue ?? 0,
            duration: item.duration.map { secondsText($0.wrappedValue) } ?? "",
            pubdate: item.pubdate?.wrappedValue ?? 0,
            rank: rank
        )
    }

    static func video(from item: RankingItemDTO, rank: Int? = nil) -> VideoItem? {
        guard let bvid = item.bvid, !bvid.isEmpty else { return nil }
        return VideoItem(
            bvid: bvid,
            title: item.title ?? "加载失败",
            coverURL: url(from: item.pic),
            upName: item.owner?.name ?? "未知 UP 主",
            viewCount: item.stat?.view?.wrappedValue ?? 0,
            danmakuCount: item.stat?.danmaku?.wrappedValue ?? 0,
            duration: item.duration.map { secondsText($0.wrappedValue) } ?? "",
            pubdate: item.pubdate?.wrappedValue ?? 0,
            rank: rank
        )
    }

    static func video(from item: SearchResultDTO) -> VideoItem? {
        guard let bvid = item.bvid, !bvid.isEmpty else { return nil }
        let cleanTitle = stripHTML(item.title ?? "加载失败")
        return VideoItem(
            bvid: bvid,
            title: cleanTitle,
            coverURL: url(from: item.pic),
            upName: item.author ?? "未知 UP 主",
            viewCount: item.play?.wrappedValue ?? 0,
            danmakuCount: item.videoReview?.wrappedValue ?? 0,
            duration: item.duration?.wrappedValue ?? "",
            pubdate: item.pubdate?.wrappedValue ?? 0
        )
    }

    static func user(from item: SearchResultDTO) -> UserItem? {
        guard let mid = item.mid?.wrappedValue, mid > 0 else { return nil }
        return UserItem(
            mid: Int64(mid),
            name: item.uname ?? "未知用户",
            faceURL: url(from: item.upic),
            fans: item.fans?.wrappedValue ?? 0,
            videoCount: item.videos?.wrappedValue ?? 0,
            sign: item.usign ?? ""
        )
    }

    static func stripHTML(_ value: String) -> String {
        value
            .replacingOccurrences(of: "<em class=\"keyword\">", with: "")
            .replacingOccurrences(of: "</em>", with: "")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
    }

    static func relativeTime(_ timestamp: Int) -> String {
        guard timestamp > 0 else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
        } else if Calendar.current.isDateInYesterday(date) {
            formatter.dateFormat = "昨天"
        } else {
            formatter.dateFormat = "MM-dd"
        }
        return formatter.string(from: date)
    }

    static func secondsText(_ seconds: Int) -> String {
        guard seconds > 0 else { return "" }
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
}

// MARK: - BV / AV

private let xorCode: UInt64 = 23442827791579
private let maskCode: UInt64 = 2251799813685247
private let maxAid: UInt64 = 1 << 51
private let bvAlphabet: [UInt8] = [70, 99, 119, 65, 80, 78, 75, 84, 77, 117, 103, 51, 71, 86, 53, 76, 106, 55, 69, 74, 110, 72, 112, 87, 115, 120, 52, 116, 98, 56, 104, 97, 89, 101, 118, 105, 113, 66, 122, 54, 114, 107, 67, 121, 49, 50, 109, 85, 83, 68, 81, 88, 57, 82, 100, 111, 90, 102]
private let bvBase: UInt64 = 58

func bv2av(_ bvid: String) -> Int64 {
    guard bvid.count >= 12 else { return 0 }
    var bytes = Array(bvid.utf8)
    guard bytes.count >= 10 else { return 0 }
    bytes.swapAt(3, 9)
    bytes.swapAt(4, 7)
    let prefix = String(decoding: bytes.dropFirst(3), as: UTF8.self)
    var value: UInt64 = 0
    for char in prefix {
        guard let byte = char.utf8.first, let index = bvAlphabet.firstIndex(of: byte) else { continue }
        value = value * bvBase + UInt64(index)
    }
    return Int64((value & maskCode) ^ xorCode)
}

func av2bv(_ avid: Int64) -> String {
    var bytes = Array("BV1000000000".utf8)
    var index = bytes.count - 1
    var temp = (maxAid | UInt64(avid)) ^ xorCode
    while temp != 0 {
        bytes[index] = bvAlphabet[Int(temp % bvBase)]
        temp /= bvBase
        index -= 1
    }
    bytes.swapAt(3, 9)
    bytes.swapAt(4, 7)
    return String(decoding: bytes, as: UTF8.self)
}

extension String {
    var shortened: String {
        guard let value = Int(self) else { return self }
        if value >= 100_000_000 {
            return String(format: "%.1f 亿", Double(value) / 100_000_000)
        }
        if value >= 10_000 {
            return String(format: "%.1f 万", Double(value) / 10_000)
        }
        return self
    }
}

extension Int {
    var compactText: String { String(self).shortened }
}
