import Foundation
import RxSwift
import RxCocoa
import SwifterSwift

enum SearchResultItem: Hashable {
    case video(VideoItem)
    case user(UserItem)
    case bangumi(BangumiSummary)
    case article(ArticleSummary)
}

final class SearchViewModel {
    struct Input {
        let search: PublishRelay<String>
        let loadMore: PublishRelay<Void>
        let scope: PublishRelay<SearchType>
    }

    struct Output {
        let results: Driver<[SearchResultItem]>
        let hotWords: Driver<[String]>
        let isLoading: Driver<Bool>
        let error: Driver<BiliError>
        let hasMore: Driver<Bool>
    }

    private let client: BiliClient
    private let resultsRelay = BehaviorRelay<[SearchResultItem]>(value: [])
    private let hotRelay = BehaviorRelay<[String]>(value: [])
    private let loadingRelay = BehaviorRelay<Bool>(value: false)
    private let errorRelay = PublishRelay<BiliError>()
    private let hasMoreRelay = BehaviorRelay<Bool>(value: false)
    private let disposeBag = DisposeBag()

    private var keyword = ""
    private var type: SearchType = .video
    private var page = 1
    private var isLoading = false
    private var endReached = false

    init(client: BiliClient = AppContext.shared.client) {
        self.client = client
    }

    func transform(input: Input) -> Output {
        input.search
            .subscribe(onNext: { [weak self] keyword in
                self?.search(keyword: keyword)
            })
            .disposed(by: disposeBag)

        input.loadMore
            .subscribe(onNext: { [weak self] in
                self?.loadMore()
            })
            .disposed(by: disposeBag)

        input.scope
            .subscribe(onNext: { [weak self] type in
                guard let self else { return }
                self.type = type
                if !self.keyword.isEmpty {
                    self.search(keyword: self.keyword)
                }
            })
            .disposed(by: disposeBag)

        return Output(
            results: resultsRelay.asDriver(),
            hotWords: hotRelay.asDriver(),
            isLoading: loadingRelay.asDriver(),
            error: errorRelay.asDriver(onErrorJustReturn: .unknown),
            hasMore: hasMoreRelay.asDriver()
        )
    }

    func loadHotWords() {
        guard hotRelay.value.isEmpty else { return }
        client.requestJSON(.hotWords)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] object in
                guard let self else { return }
                let list: [[String: Any]]
                if let dictionary = object as? [String: Any] {
                    list = dictionary["list"] as? [[String: Any]] ?? []
                } else if let array = object as? [[String: Any]] {
                    list = array
                } else {
                    list = []
                }
                self.hotRelay.accept(list.compactMap { $0["keyword"] as? String })
            })
            .disposed(by: disposeBag)
    }

    private func search(keyword: String) {
        let trimmed = keyword.trimmed
        guard !trimmed.isEmpty else { return }
        self.keyword = trimmed
        page = 1
        endReached = false
        resultsRelay.accept([])
        hasMoreRelay.accept(false)
        fetch()
    }

    private func loadMore() {
        guard !isLoading, !endReached, !keyword.isEmpty else { return }
        page += 1
        fetch()
    }

    private func fetch() {
        guard !isLoading else { return }
        isLoading = true
        loadingRelay.accept(true)
        let requestedPage = page
        let requestedType = type

        let searchRequest: Single<SearchDataDTO> = client.request(.search(keyword: keyword, type: requestedType, page: requestedPage))
        searchRequest
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] data in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                let items: [SearchResultItem]
                switch requestedType {
                case .video:
                    items = (data.result ?? []).compactMap { VideoMapper.video(from: $0) }.map { .video($0) }
                case .user:
                    items = (data.result ?? []).compactMap { VideoMapper.user(from: $0) }.map { .user($0) }
                case .bangumi:
                    items = (data.result ?? []).compactMap(P1Mapper.bangumi).map { .bangumi($0) }
                case .article:
                    items = (data.result ?? []).compactMap(P1Mapper.article).map { .article($0) }
                }
                if requestedPage == 1 {
                    self.resultsRelay.accept(items)
                } else {
                    self.resultsRelay.accept(self.resultsRelay.value + items)
                }
                self.endReached = items.isEmpty
                self.hasMoreRelay.accept(!items.isEmpty)
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                self.errorRelay.accept(error as? BiliError ?? .unknown)
            })
            .disposed(by: disposeBag)
    }
}
