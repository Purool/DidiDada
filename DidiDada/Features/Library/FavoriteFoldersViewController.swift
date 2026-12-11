import UIKit
import SnapKit
import RxSwift

final class FavoriteFoldersViewController: BaseViewController {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let stateView = StateView()
    private let refreshController = RefreshController()
    private var folders: [FavoriteFolder] = []

    override func setupUI() {
        title = "我的收藏"
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.rowHeight = 72
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(FavoriteFolderCell.self, forCellReuseIdentifier: FavoriteFolderCell.reuseID)
        view.addSubview(tableView)
        view.addSubview(stateView)
        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.onRetry = { [weak self] in self?.load() }
        refreshController.onRefresh = { [weak self] in self?.load() }
        refreshController.attach(to: tableView)
    }

    override func bindViewModel() {
        load()
    }

    private func load() {
        guard let mid = Int64(AppContext.shared.cookieStore.dedeUserID), mid > 0 else {
            stateView.show(.error("请先登录"))
            return
        }
        if folders.isEmpty { stateView.show(.loading) }
        AppContext.shared.p1Service.favoriteFolders(upMid: mid)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] folders in
                guard let self else { return }
                self.refreshController.endRefreshing()
                self.folders = folders
                self.tableView.reloadData()
                if folders.isEmpty {
                    self.stateView.show(.empty("暂无收藏夹"))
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

extension FavoriteFoldersViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        folders.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: FavoriteFolderCell.reuseID, for: indexPath) as! FavoriteFolderCell
        cell.configure(with: folders[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let folder = folders[indexPath.row]
        let vc = P1VideoListViewController(mode: .favorites(mediaID: folder.id, title: folder.title))
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }
}


final class FavoriteFolderCell: UITableViewCell {
    static let reuseID = "FavoriteFolderCell"

    private let titleLabel = UILabel()
    private let countLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = BiliColor.bgCard
        selectionStyle = .default
        accessoryType = .disclosureIndicator

        titleLabel.font = BiliFont.body(15, weight: .medium)
        titleLabel.textColor = BiliColor.textPrimary
        titleLabel.numberOfLines = 1

        countLabel.font = BiliFont.caption(12)
        countLabel.textColor = BiliColor.textTertiary
        countLabel.numberOfLines = 1

        contentView.addSubviews(titleLabel, countLabel)
        titleLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(20)
            make.trailing.equalToSuperview().offset(-44)
            make.top.equalToSuperview().offset(12)
        }
        countLabel.snp.makeConstraints { make in
            make.leading.equalTo(titleLabel)
            make.trailing.equalTo(titleLabel)
            make.top.equalTo(titleLabel.snp.bottom).offset(4)
            make.bottom.lessThanOrEqualToSuperview().offset(-10)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with folder: FavoriteFolder) {
        titleLabel.text = folder.title
        countLabel.text = "\(folder.mediaCount) 个内容"
    }
}
