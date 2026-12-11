import UIKit
import SnapKit
import RxSwift

final class FollowListViewController: BaseViewController {
    enum Kind: Equatable {
        case followings
        case followers

        var title: String {
            switch self {
            case .followings: return "关注列表"
            case .followers: return "粉丝列表"
            }
        }
    }

    private let mid: Int64
    private let kind: Kind
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stateView = StateView()
    private let refreshController = RefreshController()
    private var items: [UserItem] = []
    private var page = 1
    private var isLoading = false
    private var isEnd = false
    private var fansCache: [Int64: Int] = [:]
    private var loadingFans: Set<Int64> = []
    private var dataSource: UITableViewDiffableDataSource<Int, UserItem>!

    init(mid: Int64, kind: Kind) {
        self.mid = mid
        self.kind = kind
        super.init(nibName: nil, bundle: nil)
        title = kind.title
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setupUI() {
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.rowHeight = 78
        tableView.delegate = self
        tableView.register(UserCell.self, forCellReuseIdentifier: UserCell.reuseID)
        view.addSubview(tableView)
        view.addSubview(stateView)
        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        dataSource = UITableViewDiffableDataSource<Int, UserItem>(tableView: tableView) { [weak self] tableView, indexPath, item in
            let cell = tableView.dequeueReusableCell(withIdentifier: UserCell.reuseID, for: indexPath) as! UserCell
            guard let self else { return cell }
            let metaText = self.fansCache[item.mid].map { "\($0.compactText) 粉丝" } ?? (item.sign.isEmpty ? "B 站用户" : item.sign)
            cell.configure(with: item, metaText: metaText)
            self.loadFansIfNeeded(item.mid)
            return cell
        }

        stateView.onRetry = { [weak self] in self?.load(reset: true) }
        refreshController.onRefresh = { [weak self] in self?.load(reset: true) }
        refreshController.attach(to: tableView)
    }

    override func bindViewModel() {
        load(reset: true)
    }

    private func loadFansIfNeeded(_ mid: Int64) {
        guard fansCache[mid] == nil, !loadingFans.contains(mid) else { return }
        loadingFans.insert(mid)
        AppContext.shared.p1Service.fans(mid: mid)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] fans in
                guard let self else { return }
                self.loadingFans.remove(mid)
                self.fansCache[mid] = fans
                if let index = self.items.firstIndex(where: { $0.mid == mid }) {
                    self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                }
            }, onFailure: { [weak self] _ in
                self?.loadingFans.remove(mid)
            })
            .disposed(by: disposeBag)
    }

    private func load(reset: Bool) {
        guard !isLoading else { return }
        isLoading = true
        if reset {
            page = 1
            isEnd = false
            if items.isEmpty { stateView.show(.loading) }
        }

        let request: Single<[UserItem]>
        switch kind {
        case .followings:
            request = AppContext.shared.p1Service.followings(mid: mid, page: page)
        case .followers:
            request = AppContext.shared.p1Service.followers(mid: mid, page: page)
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
                self.isEnd = newItems.count < 20
                var snapshot = NSDiffableDataSourceSnapshot<Int, UserItem>()
                snapshot.appendSections([0])
                snapshot.appendItems(self.items, toSection: 0)
                self.dataSource.apply(snapshot, animatingDifferences: true)
                if self.items.isEmpty {
                    self.stateView.show(.empty("暂无用户"))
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
}

extension FollowListViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let item = dataSource.itemIdentifier(for: indexPath) else { return }
        AppRouter.shared.push(.user(mid: item.mid))
    }

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard !isEnd, !isLoading, indexPath.row >= items.count - 3 else { return }
        page += 1
        load(reset: false)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard kind == .followings,
              let item = dataSource.itemIdentifier(for: indexPath),
              let currentMid = Int64(AppContext.shared.cookieStore.dedeUserID),
              currentMid == mid else { return nil }
        let action = UIContextualAction(style: .destructive, title: "取关") { [weak self] _, _, completion in
            guard let self else { completion(false); return }
            AppContext.shared.p1Service.unfollow(mid: item.mid)
                .observe(on: MainScheduler.instance)
                .subscribe(onSuccess: { [weak self] in
                    guard let self else { return }
                    self.items.removeAll { $0.id == item.id }
                    var snapshot = self.dataSource.snapshot()
                    snapshot.deleteItems([item])
                    self.dataSource.apply(snapshot, animatingDifferences: true)
                    if self.items.isEmpty { self.stateView.show(.empty("暂无用户")) }
                    completion(true)
                }, onFailure: { [weak self] error in
                    self?.showError(error)
                    completion(false)
                })
                .disposed(by: self.disposeBag)
        }
        return UISwipeActionsConfiguration(actions: [action])
    }
}
