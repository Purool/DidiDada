import Foundation

// MARK: - 收藏夹

struct FavoriteFolder: Hashable, Identifiable {
    let id: Int64
    let title: String
    let mediaCount: Int
}

struct FavoriteFolderDataDTO: Decodable {
    let list: [FavoriteFolderDTO]?
}

struct FavoriteFolderDTO: Decodable {
    let id: FlexibleInt?
    let title: String?
    let mediaCount: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case id, title
        case mediaCount = "media_count"
    }
}

struct FavoriteMediaDataDTO: Decodable {
    let medias: [FavoriteMediaDTO]?
}

struct FavoriteMediaDTO: Decodable {
    let id: FlexibleInt?
    let bvid: String?
    let bvID: String?
    let title: String?
    let cover: String?
    let upper: OwnerDTO?
    let cntInfo: FavoriteCountDTO?
    let duration: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case id, bvid, title, cover, upper, duration
        case bvID = "bv_id"
        case cntInfo = "cnt_info"
    }
}

struct FavoriteCountDTO: Decodable {
    let play: FlexibleInt?
    let danmaku: FlexibleInt?
}

// MARK: - 搜索扩展：番剧 / 专栏

struct BangumiSummary: Hashable, Identifiable {
    let seasonID: Int64
    let mediaID: Int64
    let title: String
    let coverURL: URL?
    let style: String
    let area: String
    let score: Double
    let desc: String

    var id: Int64 { seasonID }
}

struct ArticleSummary: Hashable, Identifiable {
    let cvid: Int64
    let title: String
    let coverURL: URL?
    let desc: String
    let category: String
    let viewCount: Int

    var id: Int64 { cvid }
}

// MARK: - 番剧详情

struct BangumiDetail: Hashable {
    let seasonID: Int64
    let title: String
    let coverURL: URL?
    let evaluate: String
    let styles: String
    let areas: String
    let score: Double
    let episodes: [BangumiEpisode]
}

struct BangumiEpisode: Hashable, Identifiable {
    let epid: Int64
    let aid: Int64
    let cid: Int64
    let title: String
    let longTitle: String
    let coverURL: URL?

    var id: Int64 { epid }
}

// MARK: - 历史 / 稍后再看

struct P1Video: Hashable, Identifiable {
    let video: VideoItem
    let historyAID: Int64?
    let watchLaterBVID: String?

    var id: String { video.id }

    init(video: VideoItem, historyAID: Int64? = nil, watchLaterBVID: String? = nil) {
        self.video = video
        self.historyAID = historyAID
        self.watchLaterBVID = watchLaterBVID
    }
}

struct HistoryDataDTO: Decodable {
    let list: [HistoryItemDTO]

    private struct Container: Decodable {
        let list: [HistoryItemDTO]?
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let array = try? container.decode([HistoryItemDTO].self) {
            list = array
            return
        }
        if let object = try? container.decode(Container.self) {
            list = object.list ?? []
            return
        }
        list = []
    }
}

struct HistoryItemDTO: Decodable {
    let title: String?
    let pic: String?
    let cover: String?
    let owner: OwnerDTO?
    let authorName: String?
    let bvid: String?
    let aid: FlexibleInt?
    let business: String?
    let history: HistoryInfoDTO?
    let duration: FlexibleInt?
    let progress: FlexibleInt?
    let viewAt: FlexibleInt?
    let stat: StatDTO?

    enum CodingKeys: String, CodingKey {
        case title, pic, cover, owner, bvid, aid, business, history, duration, progress, stat
        case authorName = "author_name"
        case viewAt = "view_at"
    }
}

struct HistoryInfoDTO: Decodable {
    let oid: FlexibleInt?
    let bvid: String?
    let business: String?
}

struct WatchLaterDataDTO: Decodable {
    let list: [WatchLaterItemDTO]?
}

struct WatchLaterItemDTO: Decodable {
    let aid: FlexibleInt?
    let bvid: String?
    let title: String?
    let pic: String?
    let owner: OwnerDTO?
    let stat: StatDTO?
    let duration: FlexibleInt?
    let progress: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case aid, bvid, title, pic, owner, stat, duration, progress
    }
}

// MARK: - 关注 / 粉丝

struct FollowListDataDTO: Decodable {
    let list: [FollowUserDTO]?
}

struct FollowUserDTO: Decodable {
    let mid: FlexibleInt?
    let uname: String?
    let face: String?
    let sign: String?
    let attribute: FlexibleInt?
}

enum P1Mapper {
    static func folder(from item: FavoriteFolderDTO) -> FavoriteFolder? {
        guard let id = item.id?.wrappedValue, id > 0 else { return nil }
        return FavoriteFolder(
            id: Int64(id),
            title: item.title?.isEmpty == false ? item.title! : "未命名收藏夹",
            mediaCount: item.mediaCount?.wrappedValue ?? 0
        )
    }

    static func favoriteVideo(from item: FavoriteMediaDTO) -> P1Video? {
        let bvid = item.bvid ?? item.bvID
        let aid = item.id?.wrappedValue ?? 0
        guard let resolvedBVID = resolvedBVID(bvid: bvid, aid: aid) else { return nil }
        let video = VideoItem(
            bvid: resolvedBVID,
            title: item.title ?? "加载失败",
            coverURL: VideoMapper.url(from: item.cover),
            upName: item.upper?.name ?? "未知 UP 主",
            viewCount: item.cntInfo?.play?.wrappedValue ?? 0,
            danmakuCount: item.cntInfo?.danmaku?.wrappedValue ?? 0,
            duration: item.duration.map { VideoMapper.secondsText($0.wrappedValue) } ?? ""
        )
        return P1Video(video: video)
    }

    static func historyVideo(from item: HistoryItemDTO) -> P1Video? {
        let aid = item.aid?.wrappedValue ?? item.history?.oid?.wrappedValue ?? 0
        let bvid = item.bvid ?? item.history?.bvid
        guard let resolvedBVID = resolvedBVID(bvid: bvid, aid: aid) else { return nil }
        let video = VideoItem(
            bvid: resolvedBVID,
            title: item.title ?? "加载失败",
            coverURL: VideoMapper.url(from: item.pic ?? item.cover),
            upName: item.owner?.name ?? item.authorName ?? "未知 UP 主",
            viewCount: item.stat?.view?.wrappedValue ?? 0,
            danmakuCount: item.stat?.danmaku?.wrappedValue ?? 0,
            duration: item.duration.map { VideoMapper.secondsText($0.wrappedValue) } ?? ""
        )
        let deleteAID = aid > 0 ? Int64(aid) : bv2av(resolvedBVID)
        return P1Video(video: video, historyAID: deleteAID)
    }

    static func watchLaterVideo(from item: WatchLaterItemDTO) -> P1Video? {
        let aid = item.aid?.wrappedValue ?? 0
        guard let resolvedBVID = resolvedBVID(bvid: item.bvid, aid: aid) else { return nil }
        let video = VideoItem(
            bvid: resolvedBVID,
            title: item.title ?? "加载失败",
            coverURL: VideoMapper.url(from: item.pic),
            upName: item.owner?.name ?? "未知 UP 主",
            viewCount: item.stat?.view?.wrappedValue ?? 0,
            danmakuCount: item.stat?.danmaku?.wrappedValue ?? 0,
            duration: item.duration.map { VideoMapper.secondsText($0.wrappedValue) } ?? ""
        )
        return P1Video(video: video, watchLaterBVID: resolvedBVID)
    }

    static func bangumi(from item: SearchResultDTO) -> BangumiSummary? {
        guard let seasonID = item.seasonID?.wrappedValue, seasonID > 0 else { return nil }
        return BangumiSummary(
            seasonID: Int64(seasonID),
            mediaID: Int64(item.mediaID?.wrappedValue ?? 0),
            title: VideoMapper.stripHTML(item.title ?? "加载失败"),
            coverURL: VideoMapper.url(from: item.cover),
            style: item.styles ?? "",
            area: item.areas ?? "",
            score: item.mediaScore?.score ?? 0,
            desc: item.desc ?? ""
        )
    }

    static func article(from item: SearchResultDTO) -> ArticleSummary? {
        guard let cvid = item.articleID?.wrappedValue, cvid > 0 else { return nil }
        let cover = VideoMapper.url(from: item.imageUrls?.first)
        return ArticleSummary(
            cvid: Int64(cvid),
            title: VideoMapper.stripHTML(item.title ?? "加载失败"),
            coverURL: cover,
            desc: VideoMapper.stripHTML(item.desc ?? ""),
            category: item.categoryName ?? "专栏",
            viewCount: item.view?.wrappedValue ?? 0
        )
    }

    static func bangumiDetail(from dictionary: [String: Any], episodes: [BangumiEpisode]) -> BangumiDetail? {
        guard let result = dictionary["result"] as? [String: Any] else { return nil }
        let rating = result["rating"] as? [String: Any]
        let styles = (result["styles"] as? [String])?.joined(separator: " / ") ?? ""
        let areas = (result["areas"] as? [String])?.joined(separator: " / ") ?? ""
        return BangumiDetail(
            seasonID: Int64((result["season_id"] as? NSNumber)?.int64Value ?? 0),
            title: result["title"] as? String ?? "番剧",
            coverURL: VideoMapper.url(from: result["cover"] as? String),
            evaluate: result["evaluate"] as? String ?? "",
            styles: styles,
            areas: areas,
            score: (rating?["score"] as? NSNumber)?.doubleValue ?? 0,
            episodes: episodes
        )
    }

    static func bangumiEpisodes(from dictionary: [String: Any]) -> [BangumiEpisode] {
        guard let result = dictionary["result"] as? [String: Any],
              let main = result["main_section"] as? [String: Any],
              let list = main["episodes"] as? [[String: Any]] else { return [] }
        return list.compactMap { ep in
            guard let epid = (ep["id"] as? NSNumber)?.int64Value, epid > 0 else { return nil }
            return BangumiEpisode(
                epid: epid,
                aid: (ep["aid"] as? NSNumber)?.int64Value ?? 0,
                cid: (ep["cid"] as? NSNumber)?.int64Value ?? 0,
                title: ep["title"] as? String ?? "第 \(epid) 话",
                longTitle: ep["long_title"] as? String ?? "",
                coverURL: VideoMapper.url(from: ep["cover"] as? String)
            )
        }
    }

    static func user(from item: FollowUserDTO) -> UserItem? {
        guard let mid = item.mid?.wrappedValue, mid > 0 else { return nil }
        return UserItem(
            mid: Int64(mid),
            name: item.uname ?? "未知用户",
            faceURL: VideoMapper.url(from: item.face),
            fans: 0,
            videoCount: 0,
            sign: item.sign ?? ""
        )
    }

    private static func resolvedBVID(bvid: String?, aid: Int) -> String? {
        if let bvid, !bvid.isEmpty { return bvid }
        if aid > 0 { return av2bv(Int64(aid)) }
        return nil
    }
}
