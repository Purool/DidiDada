import Foundation
import RxSwift

final class P1Service {
    private let client: BiliClient

    init(client: BiliClient = AppContext.shared.client) {
        self.client = client
    }

    func favoriteFolders(upMid: Int64) -> Single<[FavoriteFolder]> {
        let request: Single<FavoriteFolderDataDTO> = client.request(.createdFavorites(upMid: upMid))
        return request.map { data in
            (data.list ?? []).compactMap(P1Mapper.folder)
        }
    }

    func favoriteItems(mediaID: Int64, page: Int) -> Single<[P1Video]> {
        let request: Single<FavoriteMediaDataDTO> = client.request(.favoriteItems(mediaID: mediaID, page: page))
        return request.map { data in
            (data.medias ?? []).compactMap(P1Mapper.favoriteVideo)
        }
    }

    func history(page: Int) -> Single<[P1Video]> {
        let request: Single<HistoryDataDTO> = client.request(.history(page: page))
        return request.map { data in
            (data.list ?? []).compactMap(P1Mapper.historyVideo)
        }
    }

    func watchLater() -> Single<[P1Video]> {
        let request: Single<WatchLaterDataDTO> = client.request(.watchLater)
        return request.map { data in
            (data.list ?? []).compactMap(P1Mapper.watchLaterVideo)
        }
    }

    func fans(mid: Int64) -> Single<Int> {
        let request: Single<RelationStatDTO> = client.request(.relationStat(mid: mid))
        return request.map { $0.follower?.wrappedValue ?? 0 }
    }

    func followings(mid: Int64, page: Int) -> Single<[UserItem]> {
        let request: Single<FollowListDataDTO> = client.request(.followings(mid: mid, page: page))
        return request.map { data in
            (data.list ?? []).compactMap(P1Mapper.user)
        }
    }

    func followers(mid: Int64, page: Int) -> Single<[UserItem]> {
        let request: Single<FollowListDataDTO> = client.request(.followers(mid: mid, page: page))
        return request.map { data in
            (data.list ?? []).compactMap(P1Mapper.user)
        }
    }

    func deleteHistory(aid: Int64) -> Single<Void> {
        client.post(
            path: "/x/v2/history/delete?kid=archive_\(aid)",
            parameters: [:],
            referer: "https://www.bilibili.com/"
        )
    }

    func clearHistory() -> Single<Void> {
        client.post(path: "/x/v2/history/clear", parameters: [:], referer: "https://www.bilibili.com/")
    }

    func removeWatchLater(bvid: String) -> Single<Void> {
        client.post(
            path: "/x/v2/history/toview/del",
            parameters: ["aid": bv2av(bvid)],
            referer: "https://www.bilibili.com/"
        )
    }

    func addWatchLater(bvid: String) -> Single<Void> {
        client.post(
            path: "/x/v2/history/toview/add",
            parameters: ["bvid": bvid],
            referer: "https://www.bilibili.com/video/\(bvid)/"
        )
    }

    func bangumiDetail(seasonID: Int64) -> Single<BangumiDetail> {
        let seasonURL = "https://api.bilibili.com/pgc/view/web/season?season_id=\(seasonID)"
        let sectionURL = "https://api.bilibili.com/pgc/web/season/section?season_id=\(seasonID)"
        let season: Single<[String: Any]> = client.getJSON(url: seasonURL, referer: "https://www.bilibili.com/bangumi/play/ss\(seasonID)")
        let section: Single<[String: Any]> = client.getJSON(url: sectionURL, referer: "https://www.bilibili.com/bangumi/play/ss\(seasonID)")
        return Single.zip(season, section).map { seasonJSON, sectionJSON in
            let episodes = P1Mapper.bangumiEpisodes(from: sectionJSON)
            guard let detail = P1Mapper.bangumiDetail(from: seasonJSON, episodes: episodes) else {
                throw BiliError.noData
            }
            return detail
        }
    }

    func bangumiPlayURL(epID: Int64) -> Single<URL> {
        let url = "https://api.bilibili.com/pgc/player/web/playurl?ep_id=\(epID)&qn=64&fnval=1&fnver=0&fourk=1"
        let request: Single<[String: Any]> = client.getJSON(url: url, referer: "https://www.bilibili.com/bangumi/play/ep\(epID)")
        return request.map { dictionary in
            guard let result = dictionary["result"] as? [String: Any],
                  let durl = result["durl"] as? [[String: Any]],
                  let raw = durl.first?["url"] as? String,
                  let url = URL(string: raw.replacingOccurrences(of: "\\u0026", with: "&")) else {
                throw BiliError.noData
            }
            return url
        }
    }

    func addFavorite(aid: Int64, mediaID: Int64) -> Single<Void> {
        client.post(
            path: "/x/v3/fav/resource/deal",
            parameters: [
                "rid": aid,
                "type": 2,
                "add_media_ids": String(mediaID),
                "del_media_ids": ""
            ],
            referer: "https://www.bilibili.com/"
        )
    }

    func unfollow(mid: Int64) -> Single<Void> {
        client.follow(mid: mid, follow: false)
    }
}
