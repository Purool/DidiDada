import UIKit
import SnapKit
import RxSwift

enum P1VideoListMode {
    case favorites(mediaID: Int64, title: String)
    case history
    case watchLater

    var title: String {
        switch self {
        case .favorites(_, let title): return title
        case .history: return "观看历史"
        case .watchLater: return "稍后再看"
        }
    }
}

final class P1VideoListViewController: BaseViewController {
    private let mode: P1VideoListMode
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stateView = StateView()
    private let refreshController = RefreshController()

    private var items: [P1Video] = []
    private var page = 1
    private var isLoading = false
    private var isEnd = false
    private var dataSource: UITableViewDiffableDataSource<Int, P1Video>!

    init(mode: P1VideoListMode) {
        self.mode = mode
        super.init(nibName: nil, bundle: nil)
        self.title = mode.title
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setupUI() {
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.rowHeight = 95
        tableView.delegate = self
        tableView.register(VideoRowCell.self, forCellReuseIdentifier: VideoRowCell.reuseID)
        tableView.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 20, right: 0)
        view.addSubview(tableView)
        view.addSubview(stateView)

        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        dataSource = UITableViewDiffableDataSource<Int, P1Video>(tableView: tableView) { tableView, indexPath, item in
            let cell = tableView.dequeueReusableCell(withIdentifier: VideoRowCell.reuseID, for: indexPath) as! VideoRowCell
            cell.configure(with: item.video)
            return cell
        }

        stateView.onRetry = { [weak self] in self?.load(reset: true) }
        refreshController.onRefresh = { [weak self] in self?.load(reset: true) }
        refreshController.attach(to: tableView)

        if case .history = mode {
            navigationItem.rightBarButtonItem = UIBarButtonItem(title: "清空", style: .plain, target: self, action: #selector(clearHistory))
        }
    }

    override func bindViewModel() {
        load(reset: true)
    }

    private func load(reset: Bool) {
        guard !isLoading else { return }
        isLoading = true
        if reset {
            page = 1
            isEnd = false
            if items.isEmpty { stateView.show(.loading) }
        }

        let request: Single<[P1Video]>
        switch mode {
        case .favorites(let mediaID, _):
            request = AppContext.shared.p1Service.favoriteItems(mediaID: mediaID, page: page)
        case .history:
            request = AppContext.shared.p1Service.history(page: page)
        case .watchLater:
            request = AppContext.shared.p1Service.watchLater()
        }

        request
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] newItems in
                guard let self else { return }
                self.isLoading = false
                self.refreshController.endRefreshing()
                if reset {
                    self.items = newItems
                } else {
                    let existing = Set(self.items.map(\.id))
                    self.items.append(contentsOf: newItems.filter { !existing.contains($0.id) })
                }
                self.isEnd = !self.supportsPaging || newItems.count < 20
                self.applySnapshot()
                if self.items.isEmpty {
                    self.stateView.show(.empty(self.emptyText))
                } else {
                    self.stateView.hide()
                }
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.isLoading = false
                self.refreshController.endRefreshing()
                if self.items.isEmpty {
                    self.stateView.show(.error((error as? BiliError)?.errorDescription ?? "加载失败"))
                } else {
                    self.showError(error)
                }
            })
            .disposed(by: disposeBag)
    }

    private var supportsPaging: Bool {
        if case .watchLater = mode { return false }
        return true
    }

    private var emptyText: String {
        switch mode {
        case .favorites: return "收藏夹是空的"
        case .history: return "还没有观看记录"
        case .watchLater: return "稍后再看是空的"
        }
    }

    private func applySnapshot() {
        var snapshot = NSDiffableDataSourceSnapshot<Int, P1Video>()
        snapshot.appendSections([0])
        snapshot.appendItems(items, toSection: 0)
        dataSource.apply(snapshot, animatingDifferences: true)
    }

    @objc private func clearHistory() {
        let alert = UIAlertController(title: "清空历史", message: "确定清空全部观看历史吗？", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "清空", style: .destructive) { [weak self] _ in
            guard let self else { return }
            AppContext.shared.p1Service.clearHistory()
                .observe(on: MainScheduler.instance)
                .subscribe(onSuccess: { [weak self] in
                    self?.items = []
                    self?.applySnapshot()
                    self?.stateView.show(.empty("还没有观看记录"))
                }, onFailure: { [weak self] error in
                    self?.showError(error)
                })
                .disposed(by: self.disposeBag)
        })
        present(alert, animated: true)
    }

    private func delete(item: P1Video) {
        let request: Single<Void>
        if let aid = item.historyAID {
            request = AppContext.shared.p1Service.deleteHistory(aid: aid)
        } else if let bvid = item.watchLaterBVID {
            request = AppContext.shared.p1Service.removeWatchLater(bvid: bvid)
        } else {
            return
        }
        request
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] in
                guard let self else { return }
                self.items.removeAll { $0.id == item.id }
                var snapshot = self.dataSource.snapshot()
                snapshot.deleteItems([item])
                self.dataSource.apply(snapshot, animatingDifferences: true)
                if self.items.isEmpty { self.stateView.show(.empty(self.emptyText)) }
            }, onFailure: { [weak self] error in
                self?.showError(error)
            })
            .disposed(by: disposeBag)
    }
}

extension P1VideoListViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let item = dataSource.itemIdentifier(for: indexPath) else { return }
        AppRouter.shared.push(.video(bvid: item.video.bvid))
    }

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard supportsPaging, !isEnd, !isLoading, indexPath.row >= items.count - 3 else { return }
        page += 1
        load(reset: false)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard let item = dataSource.itemIdentifier(for: indexPath) else { return nil }
        switch mode {
        case .favorites: return nil
        case .history:
            guard item.historyAID != nil else { return nil }
        case .watchLater:
            guard item.watchLaterBVID != nil else { return nil }
        }
        let action = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, completion in
            self?.delete(item: item)
            completion(true)
        }
        return UISwipeActionsConfiguration(actions: [action])
    }
}
