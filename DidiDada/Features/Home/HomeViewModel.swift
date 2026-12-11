import Foundation
import RxSwift
import RxCocoa

final class HomeService {
    private let client: BiliClient

    init(client: BiliClient = AppContext.shared.client) {
        self.client = client
    }

    func fetch(cursor: HomeCursor) -> Single<[VideoItem]> {
        let request: Single<RecommendDataDTO> = client.request(.recommend(cursor))
        return request.map { data in
            data.item?.compactMap { VideoMapper.video(from: $0) } ?? []
        }
    }
}

final class HomeViewModel {
    struct Input {
        let refresh: PublishRelay<Void>
        let loadMore: PublishRelay<Void>
    }

    struct Output {
        let items: Driver<[VideoItem]>
        let isLoading: Driver<Bool>
        let error: Driver<BiliError>
        let endReached: Driver<Bool>
    }

    private let service: HomeService
    private let itemsRelay = BehaviorRelay<[VideoItem]>(value: [])
    private let loadingRelay = BehaviorRelay<Bool>(value: false)
    private let errorRelay = PublishRelay<BiliError>()
    private let endRelay = BehaviorRelay<Bool>(value: false)
    private let disposeBag = DisposeBag()

    private var cursor = HomeCursor()
    private var isLoading = false
    private var seen = Set<String>()

    init(service: HomeService = HomeService()) {
        self.service = service
    }

    func transform(input: Input) -> Output {
        input.refresh
            .subscribe(onNext: { [weak self] in self?.refresh() })
            .disposed(by: disposeBag)
        input.loadMore
            .subscribe(onNext: { [weak self] in self?.loadMore() })
            .disposed(by: disposeBag)

        return Output(
            items: itemsRelay.asDriver(),
            isLoading: loadingRelay.asDriver(),
            error: errorRelay.asDriver(onErrorJustReturn: .unknown),
            endReached: endRelay.asDriver()
        )
    }

    func refresh() {
        guard !isLoading else { return }
        isLoading = true
        loadingRelay.accept(true)
        cursor = HomeCursor()
        seen.removeAll()
        endRelay.accept(false)

        service.fetch(cursor: cursor)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] items in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                let filtered = items.filter { self.seen.insert($0.id).inserted }
                self.itemsRelay.accept(filtered)
                self.cursor.freshIdx += 1
                self.cursor.freshIdx1h += 1
                self.endRelay.accept(filtered.isEmpty)
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                self.errorRelay.accept(error as? BiliError ?? .unknown)
            })
            .disposed(by: disposeBag)
    }

    private func loadMore() {
        guard !isLoading, !endRelay.value else { return }
        isLoading = true
        loadingRelay.accept(true)

        service.fetch(cursor: cursor)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] items in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                let fresh = items.filter { self.seen.insert($0.id).inserted }
                if fresh.isEmpty {
                    self.endRelay.accept(true)
                } else {
                    self.itemsRelay.accept(self.itemsRelay.value + fresh)
                    self.cursor.freshIdx += 1
                    self.cursor.freshIdx1h += 1
                }
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                self.errorRelay.accept(error as? BiliError ?? .unknown)
            })
            .disposed(by: disposeBag)
    }
}
