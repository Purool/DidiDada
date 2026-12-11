import UIKit
import SnapKit
import RxSwift
import Kingfisher

final class ProfileViewController: BaseViewController {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let headerView = ProfileHeaderView()
    private var entries: [(String, String)] = [
        ("person.2", "关注列表"),
        ("star", "我的收藏"),
        ("clock.arrow.circlepath", "观看历史"),
        ("memories", "稍后再看"),
        ("tv", "番剧"),
        ("doc.text", "专栏"),
        ("bubble.left.and.bubble.right", "私信"),
        ("gear", "设置"),
        ("info.circle", "关于滴滴哒哒")
    ]

    override func setupUI() {
        title = "我的"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.delegate = self
        tableView.dataSource = self
        tableView.applyFloatingTabBarInset()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "ProfileCell")
        view.addSubview(tableView)
        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        headerView.onLogin = { [weak self] in
            guard let self else { return }
            AppRouter.shared.presentLogin(from: self)
        }
        headerView.onAvatar = { [weak self] in
            guard let self, !AppContext.shared.cookieStore.dedeUserID.isEmpty else { return }
            AppRouter.shared.push(.user(mid: Int64(AppContext.shared.cookieStore.dedeUserID) ?? 0))
        }
        tableView.tableHeaderView = headerView
        headerView.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 170)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(accountChanged),
            name: .accountDidChange,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshAccount()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = tableView.tableHeaderView else { return }
        let target = CGSize(width: tableView.bounds.width, height: 170)
        if header.frame.size != target {
            header.frame = CGRect(origin: .zero, size: target)
            tableView.tableHeaderView = header
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func accountChanged() {
        refreshAccount()
    }

    private func refreshAccount() {
        let loggedIn = AppContext.shared.cookieStore.isLoggedIn
        tableView.reloadData()
        guard loggedIn else {
            headerView.configure(name: "点击登录", sign: "登录后可同步收藏、历史与动态", faceURL: nil)
            return
        }
        let navRequest: Single<NavDataDTO> = AppContext.shared.client.request(.nav)
        navRequest
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] data in
                guard let self else { return }
                let levelText = data.levelInfo?.currentLevel.map { "Lv\($0)" } ?? ""
                let part = [data.uname ?? "已登录", levelText.isEmpty ? nil : levelText].compactMap { $0 }.joined(separator: "  ")
                self.headerView.configure(name: part, sign: "已登录", faceURL: VideoMapper.url(from: data.face))
            }, onFailure: { [weak self] _ in
                self?.headerView.configure(name: "已登录", sign: "账号信息加载失败", faceURL: nil)
            })
            .disposed(by: disposeBag)
    }
}

extension ProfileViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        AppContext.shared.cookieStore.isLoggedIn ? 2 : 1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 { return entries.count }
        return 1
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ProfileCell", for: indexPath)
        cell.backgroundColor = BiliColor.bgCard
        cell.textLabel?.font = BiliFont.body(15)
        cell.textLabel?.textColor = BiliColor.textPrimary
        cell.accessoryType = .disclosureIndicator
        if indexPath.section == 0 {
            let entry = entries[indexPath.row]
            cell.textLabel?.text = entry.1
            cell.imageView?.image = UIImage(systemName: entry.0)
            cell.imageView?.tintColor = BiliColor.brand
        } else {
            cell.textLabel?.text = "退出登录"
            cell.textLabel?.textColor = BiliColor.danger
            cell.imageView?.image = UIImage(systemName: "arrow.right.square")
            cell.imageView?.tintColor = BiliColor.danger
            cell.accessoryType = .none
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1 {
            logout()
            return
        }
        switch indexPath.row {
        case 0, 1, 2, 3:
            guard let mid = Int64(AppContext.shared.cookieStore.dedeUserID), mid > 0 else {
                AppRouter.shared.presentLogin(from: self)
                return
            }
            switch indexPath.row {
            case 0: AppRouter.shared.push(.followings(mid: mid))
            case 1: AppRouter.shared.push(.favorites)
            case 2: AppRouter.shared.push(.history)
            default: AppRouter.shared.push(.watchLater)
            }
        case 4:
            AppRouter.shared.push(.search(scope: .bangumi))
        case 5:
            AppRouter.shared.push(.search(scope: .article))
        case 6:
            guard AppContext.shared.cookieStore.isLoggedIn else {
                AppRouter.shared.presentLogin(from: self)
                return
            }
            AppRouter.shared.push(.messages)
        case 7:
            AppRouter.shared.push(.settings)
        default:
            showAlert(
                title: "滴滴哒哒",
                message: "一个使用 UIKit 重写的第三方 B 站客户端。\n开源协议：GPLv3\n当前为 P0 + P1 首批。"
            )
        }
    }

    private func logout() {
        let alert = UIAlertController(title: "退出登录", message: "确定要退出当前账号吗？", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "退出", style: .destructive, handler: { _ in
            AppContext.shared.cookieStore.clear()
            NotificationCenter.default.post(name: .accountDidChange, object: nil)
            self.showToast("已退出登录")
        }))
        present(alert, animated: true)
    }
}

final class ProfileHeaderView: UIView {
    var onLogin: (() -> Void)?
    var onAvatar: (() -> Void)?

    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let signLabel = UILabel()
    private let actionButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear

        avatarView.contentMode = .scaleAspectFill
        avatarView.clipsToBounds = true
        avatarView.layer.cornerRadius = 32
        avatarView.backgroundColor = BiliColor.skeleton
        avatarView.isUserInteractionEnabled = true
        avatarView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(avatarTapped)))

        nameLabel.font = BiliFont.title(20, weight: .bold)
        nameLabel.textColor = BiliColor.textPrimary
        nameLabel.numberOfLines = 1

        signLabel.font = BiliFont.caption(12)
        signLabel.textColor = BiliColor.textSecondary
        signLabel.numberOfLines = 1

        actionButton.setTitle("登录", for: .normal)
        actionButton.titleLabel?.font = BiliFont.body(13, weight: .semibold)
        actionButton.setTitleColor(BiliColor.brand, for: .normal)
        actionButton.layer.borderColor = BiliColor.brand.cgColor
        actionButton.layer.borderWidth = 1
        actionButton.layer.cornerRadius = 14
        actionButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 14, bottom: 5, right: 14)
        actionButton.addTarget(self, action: #selector(loginTapped), for: .touchUpInside)

        addSubviews(avatarView, nameLabel, signLabel, actionButton)
        avatarView.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(20)
            make.top.equalToSuperview().offset(24)
            make.width.height.equalTo(64)
        }
        nameLabel.snp.makeConstraints { make in
            make.leading.equalTo(avatarView.snp.trailing).offset(14)
            make.top.equalTo(avatarView).offset(6)
            make.trailing.lessThanOrEqualTo(actionButton.snp.leading).offset(-8)
        }
        signLabel.snp.makeConstraints { make in
            make.leading.equalTo(nameLabel)
            make.top.equalTo(nameLabel.snp.bottom).offset(6)
            make.trailing.lessThanOrEqualToSuperview().offset(-20)
        }
        actionButton.snp.makeConstraints { make in
            make.trailing.equalToSuperview().offset(-20)
            make.centerY.equalTo(avatarView)
            make.height.equalTo(30)
            make.width.equalTo(64)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(name: String, sign: String, faceURL: URL?) {
        nameLabel.text = name
        signLabel.text = sign
        avatarView.setBiliImage(url: faceURL, placeholder: UIImage(systemName: "person.crop.circle.fill"), targetSize: CGSize(width: 64, height: 64))
        actionButton.isHidden = AppContext.shared.cookieStore.isLoggedIn
    }

    @objc private func loginTapped() { onLogin?() }
    @objc private func avatarTapped() { onAvatar?() }
}
