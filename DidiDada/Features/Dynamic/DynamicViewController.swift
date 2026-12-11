import UIKit
import SnapKit
import RxSwift
import RxCocoa
import Kingfisher

struct DynamicPage {
    let items: [DynamicItem]
    let offset: String?
}

final class DynamicService {
    private let client: BiliClient

    init(client: BiliClient = AppContext.shared.client) {
        self.client = client
    }

    func fetch(offset: String? = nil, page: Int = 1) -> Single<DynamicPage> {
        client.requestJSON(.dynamicFeed(offset: offset, page: page)).map { object in
            DynamicMapper.page(from: object)
        }
    }
}

enum DynamicMapper {
    static func page(from object: Any) -> DynamicPage {
        guard let dictionary = object as? [String: Any],
              let items = dictionary["items"] as? [[String: Any]] else {
            return DynamicPage(items: [], offset: nil)
        }
        let mapped = items.compactMap { item(from: $0) }
        return DynamicPage(items: mapped, offset: dictionary["offset"] as? String)
    }

    static func item(from dictionary: [String: Any]) -> DynamicItem? {
        let modules = dictionary["modules"] as? [String: Any] ?? [:]
        let author = modules["module_author"] as? [String: Any] ?? [:]
        let dynamic = modules["module_dynamic"] as? [String: Any] ?? [:]
        let id = dictionary["id_str"] as? String
            ?? (dictionary["id"] as? Int).map(String.init)
            ?? UUID().uuidString
        let name = author["name"] as? String ?? "未知用户"
        let face = VideoMapper.url(from: author["face"] as? String)
        let timestamp = author["pub_ts"] as? Int ?? 0
        let desc = dynamic["desc"] as? [String: Any] ?? [:]
        let text = desc["text"] as? String ?? ""
        let major = dynamic["major"] as? [String: Any] ?? [:]

        var images: [URL] = []
        if let draw = major["draw"] as? [String: Any],
           let drawItems = draw["items"] as? [[String: Any]] {
            images = drawItems.compactMap { VideoMapper.url(from: $0["src"] as? String) }
        }

        var video: VideoItem?
        if let archive = major["archive"] as? [String: Any],
           let bvid = archive["bvid"] as? String {
            video = VideoItem(
                bvid: bvid,
                title: archive["title"] as? String ?? "视频",
                coverURL: VideoMapper.url(from: archive["cover"] as? String),
                upName: name,
                viewCount: 0,
                danmakuCount: 0
            )
        }

        let type = dictionary["type"] as? String ?? "DYNAMIC_TYPE_WORD"
        return DynamicItem(
            id: id,
            author: name,
            avatarURL: face,
            timeText: timestamp > 0 ? relativeTime(timestamp) : "",
            text: text,
            imageURLs: images,
            video: video,
            typeName: type
        )
    }

    static func relativeTime(_ timestamp: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "刚刚" }
        if interval < 3600 { return "\(Int(interval / 60)) 分钟前" }
        if interval < 86400 { return "\(Int(interval / 3600)) 小时前" }
        if interval < 86400 * 7 { return "\(Int(interval / 86400)) 天前" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd"
        return formatter.string(from: date)
    }
}

final class DynamicViewModel {
    struct Input {
        let refresh: PublishRelay<Void>
        let loadMore: PublishRelay<Void>
    }

    struct Output {
        let items: Driver<[DynamicItem]>
        let isLoading: Driver<Bool>
        let error: Driver<BiliError>
    }

    private let service = DynamicService()
    private let itemsRelay = BehaviorRelay<[DynamicItem]>(value: [])
    private let loadingRelay = BehaviorRelay<Bool>(value: false)
    private let errorRelay = PublishRelay<BiliError>()
    private let disposeBag = DisposeBag()
    private var offset: String?
    private var page = 1
    private var isLoading = false
    private var endReached = false
    private var seen = Set<String>()

    func transform(input: Input) -> Output {
        input.refresh.subscribe(onNext: { [weak self] in self?.refresh() }).disposed(by: disposeBag)
        input.loadMore.subscribe(onNext: { [weak self] in self?.loadMore() }).disposed(by: disposeBag)
        return Output(
            items: itemsRelay.asDriver(),
            isLoading: loadingRelay.asDriver(),
            error: errorRelay.asDriver(onErrorJustReturn: .unknown)
        )
    }

    func refresh() {
        guard !isLoading else { return }
        isLoading = true
        loadingRelay.accept(true)
        offset = nil
        page = 1
        endReached = false
        seen.removeAll()
        service.fetch(offset: nil, page: 1)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] page in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                let fresh = page.items.filter { self.seen.insert($0.id).inserted }
                self.itemsRelay.accept(fresh)
                self.offset = page.offset
                self.page = 2
                self.endReached = page.items.isEmpty
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                self.errorRelay.accept(error as? BiliError ?? .unknown)
            })
            .disposed(by: disposeBag)
    }

    private func loadMore() {
        guard !isLoading, !endReached else { return }
        isLoading = true
        loadingRelay.accept(true)
        service.fetch(offset: offset, page: page)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] page in
                guard let self else { return }
                self.isLoading = false
                self.loadingRelay.accept(false)
                let fresh = page.items.filter { self.seen.insert($0.id).inserted }
                if fresh.isEmpty {
                    self.endReached = true
                } else {
                    self.itemsRelay.accept(self.itemsRelay.value + fresh)
                    self.offset = page.offset
                    self.page += 1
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

final class DynamicViewController: BaseViewController {
    private let viewModel = DynamicViewModel()
    private let refreshRelay = PublishRelay<Void>()
    private let loadMoreRelay = PublishRelay<Void>()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stateView = StateView()
    private let refreshController = RefreshController()
    private var dataSource: UITableViewDiffableDataSource<Int, DynamicItem>!
    private var items: [DynamicItem] = []

    override func setupUI() {
        title = "动态"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 180
        tableView.applyFloatingTabBarInset()
        tableView.register(DynamicCell.self, forCellReuseIdentifier: DynamicCell.reuseID)
        tableView.delegate = self
        view.addSubviews(tableView, stateView)
        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.onRetry = { [weak self] in
            guard let self else { return }
            if AppContext.shared.cookieStore.isLoggedIn {
                self.refreshRelay.accept(())
            } else {
                AppRouter.shared.presentLogin(from: self)
            }
        }
        refreshController.attach(to: tableView)
        refreshController.onRefresh = { [weak self] in
            self?.refreshRelay.accept(())
        }

        dataSource = UITableViewDiffableDataSource<Int, DynamicItem>(tableView: tableView) { tableView, indexPath, item in
            let cell = tableView.dequeueReusableCell(withIdentifier: DynamicCell.reuseID, for: indexPath) as! DynamicCell
            cell.configure(with: item)
            return cell
        }
    }

    override func bindViewModel() {
        let output = viewModel.transform(input: .init(refresh: refreshRelay, loadMore: loadMoreRelay))
        output.items
            .drive(onNext: { [weak self] items in
                self?.apply(items)
            })
            .disposed(by: disposeBag)
        output.isLoading
            .drive(onNext: { [weak self] isLoading in
                guard let self else { return }
                if isLoading {
                    if self.items.isEmpty { self.stateView.show(.loading) }
                } else {
                    self.refreshController.endRefreshing()
                    if self.items.isEmpty {
                        if AppContext.shared.cookieStore.isLoggedIn {
                            self.stateView.show(.empty("暂时没有动态"))
                        } else {
                            self.stateView.show(.empty("登录后查看关注动态"), actionTitle: "去登录")
                        }
                    } else {
                        self.stateView.hide()
                    }
                }
            })
            .disposed(by: disposeBag)
        output.error
            .drive(onNext: { [weak self] error in
                guard let self else { return }
                self.refreshController.endRefreshing()
                if self.items.isEmpty {
                    if error.isUnauthorized {
                        self.stateView.show(.empty("登录后查看关注动态"), actionTitle: "去登录")
                    } else {
                        self.stateView.show(.error(error.errorDescription ?? "加载失败"))
                    }
                } else {
                    self.showError(error)
                }
            })
            .disposed(by: disposeBag)

        if AppContext.shared.cookieStore.isLoggedIn {
            refreshRelay.accept(())
        } else {
            stateView.show(.empty("登录后查看关注动态"), actionTitle: "去登录")
        }
    }

    private func apply(_ items: [DynamicItem]) {
        self.items = items
        var snapshot = NSDiffableDataSourceSnapshot<Int, DynamicItem>()
        snapshot.appendSections([0])
        snapshot.appendItems(items, toSection: 0)
        dataSource.apply(snapshot, animatingDifferences: true)
        if !items.isEmpty { stateView.hide() }
    }
}

extension DynamicViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard indexPath.row >= items.count - 3 else { return }
        loadMoreRelay.accept(())
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard items.indices.contains(indexPath.row) else { return }
        if let video = items[indexPath.row].video {
            AppRouter.shared.push(.video(bvid: video.bvid))
        }
    }
}
