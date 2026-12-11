import Foundation
import Alamofire

enum SearchType: String, CaseIterable {
    case video
    case user = "bili_user"

    var title: String {
        switch self {
        case .video: return "视频"
        case .user: return "用户"
        }
    }
}

enum BiliEndpoint {
    case nav
    case recommend(HomeCursor)
    case search(keyword: String, type: SearchType, page: Int)
    case ranking(rid: Int)
    case videoDetail(bvid: String)
    case playURL(bvid: String, cid: Int64, qn: Int)
    case related(bvid: String)
    case tags(bvid: String)
    case online(bvid: String, cid: Int64)
    case likeStatus(bvid: String)
    case coinCount(bvid: String)
    case favFolders(rid: Int64)
    case comments(oid: String, type: Int, page: Int)
    case dynamicFeed(offset: String?, page: Int)
    case userInfo(mid: Int64)
    case userCard(mid: Int64)
    case relationStat(mid: Int64)
    case relation(mid: Int64)
    case userVideos(mid: Int64, page: Int)
    case followings(mid: Int64, page: Int)
    case followers(mid: Int64, page: Int)
    case hotWords
    case loginQRCode

    var baseURL: String {
        switch self {
        case .hotWords:
            return "https://s.search.bilibili.com"
        case .loginQRCode:
            return "https://passport.bilibili.com"
        default:
            return "https://api.bilibili.com"
        }
    }

    var path: String {
        switch self {
        case .nav: return "/x/web-interface/nav"
        case .recommend: return "/x/web-interface/wbi/index/top/feed/rcmd"
        case .search: return "/x/web-interface/search/type"
        case .ranking: return "/x/web-interface/ranking/v2"
        case .videoDetail: return "/x/web-interface/view"
        case .playURL: return "/x/player/playurl"
        case .related: return "/x/web-interface/archive/related"
        case .tags: return "/x/tag/archive/tags"
        case .online: return "/x/player/online/total"
        case .likeStatus: return "/x/web-interface/archive/has/like"
        case .coinCount: return "/x/web-interface/archive/coins"
        case .favFolders: return "/x/v3/fav/folder/created/list-all"
        case .comments: return "/x/v2/reply"
        case .dynamicFeed: return "/x/polymer/web-dynamic/v1/feed/all"
        case .userInfo: return "/x/space/wbi/acc/info"
        case .userCard: return "/x/web-interface/card"
        case .relationStat: return "/x/relation/stat"
        case .relation: return "/x/relation"
        case .userVideos: return "/x/space/wbi/arc/search"
        case .followings: return "/x/relation/followings"
        case .followers: return "/x/relation/followers"
        case .hotWords: return "/main/hotword"
        case .loginQRCode: return "/x/passport-login/web/qrcode/generate"
        }
    }

    var query: [String: String] {
        switch self {
        case .nav, .hotWords, .loginQRCode:
            return [:]
        case .recommend(let cursor):
            return [
                "y_num": "5",
                "fresh_type": "3",
                "feed_version": "V_FAVOR_WATCH_LATER",
                "fresh_idx_1h": String(cursor.freshIdx1h),
                "fetch_row": "1",
                "fresh_idx": String(cursor.freshIdx),
                "brush": "4",
                "homepage_ver": "1",
                "ps": "20",
                "last_y_num": "5",
                "screen": "2353-686",
                "seo_info": cursor.seoInfo
            ]
        case .search(let keyword, let type, let page):
            return [
                "keyword": keyword,
                "search_type": type.rawValue,
                "page": String(page),
                "page_size": "20"
            ]
        case .ranking(let rid):
            return ["rid": String(rid), "type": "all"]
        case .videoDetail(let bvid), .related(let bvid), .tags(let bvid):
            return ["bvid": bvid]
        case .playURL(let bvid, let cid, let qn):
            return ["bvid": bvid, "cid": String(cid), "qn": String(qn), "fnval": "1", "fnver": "0", "fourk": "1"]
        case .online(let bvid, let cid):
            return ["bvid": bvid, "cid": String(cid)]
        case .likeStatus(let bvid), .coinCount(let bvid):
            return ["bvid": bvid]
        case .favFolders(let rid):
            return ["rid": String(rid), "type": "2"]
        case .comments(let oid, let type, let page):
            return ["type": String(type), "oid": oid, "sort": "1", "ps": "20", "pn": String(page)]
        case .dynamicFeed(let offset, let page):
            var query = ["type": "all", "page": String(page)]
            if let offset, !offset.isEmpty { query["offset"] = offset }
            return query
        case .userInfo(let mid), .userCard(let mid):
            return ["mid": String(mid)]
        case .relationStat(let mid):
            return ["vmid": String(mid)]
        case .relation(let mid):
            return ["fid": String(mid)]
        case .userVideos(let mid, let page):
            return ["mid": String(mid), "ps": "50", "pn": String(page), "order": "pubdate"]
        case .followings(let mid, let page), .followers(let mid, let page):
            return ["vmid": String(mid), "ps": "50", "pn": String(page), "order_type": ""]
        }
    }

    var requiresWBI: Bool {
        switch self {
        case .recommend, .ranking, .userInfo, .userVideos:
            return true
        default:
            return false
        }
    }

    var requiresCookie: Bool {
        switch self {
        case .nav, .comments, .dynamicFeed, .userVideos, .followings, .followers, .favFolders:
            return true
        default:
            return false
        }
    }

    var referer: String {
        switch self {
        case .videoDetail(let bvid), .playURL(let bvid, _, _), .related(let bvid), .tags(let bvid), .online(let bvid, _), .likeStatus(let bvid), .coinCount(let bvid):
            return "https://www.bilibili.com/video/\(bvid)/"
        case .dynamicFeed:
            return "https://t.bilibili.com/"
        case .userCard, .userInfo, .userVideos, .followings, .followers:
            return "https://space.bilibili.com/"
        default:
            return "https://www.bilibili.com/"
        }
    }

    var method: HTTPMethod { .get }
}
