import UIKit
import SnapKit
import RxSwift

private struct RankingCategory {
    let rid: Int
    let title: String
    let icon: String
    let color: UIColor
}

final class RankingsViewController: BaseViewController {
    private let categories: [RankingCategory] = [
        .init(rid: 0, title: "全站", icon: "sparkles.tv", color: .systemPink),
        .init(rid: 1, title: "动画", icon: "play.square", color: .systemPurple),
        .init(rid: 3, title: "音乐", icon: "headphones", color: .systemBlue),
        .init(rid: 129, title: "舞蹈", icon: "figure.dance", color: .systemRed),
        .init(rid: 4, title: "游戏", icon: "gamecontroller", color: .systemGreen),
        .init(rid: 36, title: "知识", icon: "lightbulb", color: .systemOrange),
        .init(rid: 188, title: "科技", icon: "camera", color: .systemTeal),
        .init(rid: 234, title: "运动", icon: "figure.run", color: .systemGreen),
        .init(rid: 223, title: "汽车", icon: "car", color: .systemBlue),
        .init(rid: 160, title: "生活", icon: "fish", color: .systemYellow),
        .init(rid: 211, title: "美食", icon: "fork.knife", color: .systemOrange),
        .init(rid: 217, title: "动物圈", icon: "pawprint", color: .systemPink),
        .init(rid: 119, title: "鬼畜", icon: "figure.roll", color: .systemBlue),
        .init(rid: 155, title: "时尚", icon: "tshirt", color: .systemPink),
        .init(rid: 5, title: "娱乐", icon: "flame", color: .systemOrange),
        .init(rid: 181, title: "影视", icon: "movieclapper", color: .systemBlue),
        .init(rid: 177, title: "纪录片", icon: "camera.shutter.button", color: .systemBlue),
        .init(rid: 23, title: "电影", icon: "sunglasses", color: .systemGreen),
        .init(rid: 11, title: "电视剧", icon: "tv", color: .systemOrange)
    ]

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    override func setupUI() {
        title = "排行榜"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.delegate = self
        tableView.dataSource = self
        tableView.applyFloatingTabBarInset()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "CategoryCell")
        view.addSubview(tableView)
        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
    }
}

extension RankingsViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        categories.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "CategoryCell", for: indexPath)
        let category = categories[indexPath.row]
        cell.backgroundColor = BiliColor.bgCard
        cell.textLabel?.text = category.title
        cell.textLabel?.font = BiliFont.body(15)
        cell.textLabel?.textColor = BiliColor.textPrimary
        cell.imageView?.image = UIImage(systemName: category.icon)
        cell.imageView?.tintColor = category.color
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let category = categories[indexPath.row]
        let list = RankingListViewController(rid: category.rid, title: category.title)
        list.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(list, animated: true)
    }
}

final class RankingListViewController: BaseViewController {
    private let rid: Int
    private let client = AppContext.shared.client
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stateView = StateView()
    private let refreshController = RefreshController()
    private var dataSource: UITableViewDiffableDataSource<Int, VideoItem>!
    private var items: [VideoItem] = []

    init(rid: Int, title: String) {
        self.rid = rid
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setupUI() {
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.rowHeight = 95
        tableView.register(VideoRowCell.self, forCellReuseIdentifier: VideoRowCell.reuseID)
        tableView.delegate = self
        view.addSubviews(tableView, stateView)
        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.onRetry = { [weak self] in
            self?.load()
        }
        refreshController.attach(to: tableView)
        refreshController.onRefresh = { [weak self] in
            self?.load()
        }

        dataSource = UITableViewDiffableDataSource<Int, VideoItem>(tableView: tableView) { tableView, indexPath, item in
            let cell = tableView.dequeueReusableCell(withIdentifier: VideoRowCell.reuseID, for: indexPath) as! VideoRowCell
            cell.configure(with: item)
            return cell
        }
    }

    override func bindViewModel() {
        load()
    }

    private func load() {
        stateView.show(.loading)
        let rankingRequest: Single<RankingDataDTO> = client.request(.ranking(rid: rid))
        rankingRequest
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] data in
                guard let self else { return }
                self.refreshController.endRefreshing()
                let list = (data.list ?? []).enumerated().compactMap { index, dto in
                    VideoMapper.video(from: dto, rank: index + 1)
                }
                self.items = list
                var snapshot = NSDiffableDataSourceSnapshot<Int, VideoItem>()
                snapshot.appendSections([0])
                snapshot.appendItems(list, toSection: 0)
                self.dataSource.apply(snapshot, animatingDifferences: true)
                if list.isEmpty {
                    self.stateView.show(.empty("暂无排行数据"))
                } else {
                    self.stateView.hide()
                }
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.refreshController.endRefreshing()
                self.stateView.show(.error((error as? BiliError)?.errorDescription ?? "加载失败"))
            })
            .disposed(by: disposeBag)
    }
}

extension RankingListViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard items.indices.contains(indexPath.row) else { return }
        AppRouter.shared.push(.video(bvid: items[indexPath.row].bvid))
    }
}
