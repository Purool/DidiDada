import UIKit
import SnapKit
import RxSwift
import Kingfisher

final class UserViewController: BaseViewController {
    private let mid: Int64
    private let client = AppContext.shared.client
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let headerView = UserHeaderView()
    private let stateView = StateView()
    private let refreshController = RefreshController()
    private var dataSource: UITableViewDiffableDataSource<Int, VideoItem>!
    private var videos: [VideoItem] = []
    private var isFollowed = false
    private var profile: UserProfile?

    init(mid: Int64) {
        self.mid = mid
        super.init(nibName: nil, bundle: nil)
        title = "用户主页"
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
        if let myMid = Int64(AppContext.shared.cookieStore.dedeUserID), myMid != mid, AppContext.shared.cookieStore.isLoggedIn {
            navigationItem.rightBarButtonItem = UIBarButtonItem(title: "私信", style: .plain, target: self, action: #selector(messageTapped))
        }
        stateView.onRetry = { [weak self] in
            self?.load()
        }
        refreshController.attach(to: tableView)
        refreshController.onRefresh = { [weak self] in
            self?.load()
        }

        headerView.onFollow = { [weak self] in
            self?.toggleFollow()
        }
        headerView.onFollowing = { [weak self] in
            guard let self else { return }
            AppRouter.shared.push(.followings(mid: self.mid))
        }
        headerView.onFollowers = { [weak self] in
            guard let self else { return }
            AppRouter.shared.push(.followers(mid: self.mid))
        }
        tableView.tableHeaderView = headerView

        dataSource = UITableViewDiffableDataSource<Int, VideoItem>(tableView: tableView) { tableView, indexPath, item in
            let cell = tableView.dequeueReusableCell(withIdentifier: VideoRowCell.reuseID, for: indexPath) as! VideoRowCell
            cell.configure(with: item)
            return cell
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = tableView.tableHeaderView else { return }
        let target = CGSize(width: tableView.bounds.width, height: 230)
        if header.frame.size != target {
            header.frame = CGRect(origin: .zero, size: target)
            tableView.tableHeaderView = header
        }
    }

    override func bindViewModel() {
        load()
    }

    private func load() {
        stateView.show(.loading)
        let cardRequest: Single<UserCardDataDTO> = client.request(.userCard(mid: mid))
        let statsRequest: Single<RelationStatDTO> = client.request(.relationStat(mid: mid))
            .catchAndReturn(RelationStatDTO(following: nil, follower: nil))
        let relationRaw: Single<RelationDTO> = client.request(.relation(mid: mid))
        let relationRequest: Single<Bool> = relationRaw
            .map { data in
                let attribute = data.attribute?.wrappedValue ?? 0
                return attribute == 2 || attribute == 6
            }
            .catchAndReturn(false)

        Single.zip(cardRequest, statsRequest, relationRequest)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] cardData, stats, followed in
                guard let self else { return }
                guard let card = cardData.card else {
                    self.refreshController.endRefreshing()
                    self.stateView.show(.error("用户信息为空"))
                    return
                }
                let profile = UserProfile(
                    mid: self.mid,
                    name: card.name ?? "未知用户",
                    faceURL: VideoMapper.url(from: card.face),
                    sign: card.sign ?? "",
                    level: card.levelInfo?.currentLevel?.wrappedValue ?? 0,
                    fans: stats.follower?.wrappedValue ?? card.fans?.wrappedValue ?? 0,
                    following: stats.following?.wrappedValue ?? card.attention?.wrappedValue ?? 0,
                    coins: 0,
                    isFollowed: followed,
                    vipText: card.vip?.label?.text ?? "",
                    officialTitle: card.officialVerify?.title ?? ""
                )
                self.profile = profile
                self.isFollowed = followed
                self.headerView.configure(profile: profile)
                self.stateView.hide()
                self.loadVideos()
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.refreshController.endRefreshing()
                self.stateView.show(.error((error as? BiliError)?.errorDescription ?? "加载失败"))
            })
            .disposed(by: disposeBag)
    }

    private func loadVideos() {
        let request: Single<SpaceArcDataDTO> = client.request(.userVideos(mid: mid, page: 1))
        request
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] data in
                guard let self else { return }
                self.refreshController.endRefreshing()
                let videos = (data.list?.vlist ?? []).compactMap { VideoMapper.video(from: $0) }
                self.videos = videos
                var snapshot = NSDiffableDataSourceSnapshot<Int, VideoItem>()
                snapshot.appendSections([0])
                snapshot.appendItems(videos, toSection: 0)
                self.dataSource.apply(snapshot, animatingDifferences: true)
            }, onFailure: { [weak self] error in
                self?.refreshController.endRefreshing()
                if let biliError = error as? BiliError, case .riskControl = biliError {
                    self?.showToast("投稿加载失败，请稍后重试")
                }
            })
            .disposed(by: disposeBag)
    }

    @objc private func messageTapped() {
        guard AppContext.shared.cookieStore.isLoggedIn else {
            AppRouter.shared.presentLogin(from: self)
            return
        }
        let chat = ChatViewController(talkerID: mid, name: profile?.name ?? "私信")
        chat.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(chat, animated: true)
    }

    private func toggleFollow() {
        guard AppContext.shared.cookieStore.isLoggedIn else {
            AppRouter.shared.presentLogin(from: self)
            return
        }
        let target = !isFollowed
        client.follow(mid: mid, follow: target)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] in
                guard let self else { return }
                self.isFollowed = target
                self.headerView.updateFollowed(target)
                self.showToast(target ? "已关注" : "已取消关注")
            }, onFailure: { [weak self] error in
                self?.showError(error)
            })
            .disposed(by: disposeBag)
    }
}

extension UserViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard videos.indices.contains(indexPath.row) else { return }
        AppRouter.shared.push(.video(bvid: videos[indexPath.row].bvid))
    }
}

final class UserHeaderView: UIView {
    var onFollow: (() -> Void)?
    var onFollowing: (() -> Void)?
    var onFollowers: (() -> Void)?

    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let signLabel = UILabel()
    private let statsLabel = UILabel()
    private let followButton = UIButton(type: .system)
    private let followingButton = UIButton(type: .system)
    private let followersButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear

        avatarView.contentMode = .scaleAspectFill
        avatarView.clipsToBounds = true
        avatarView.layer.cornerRadius = 40
        avatarView.backgroundColor = BiliColor.skeleton

        nameLabel.font = BiliFont.title(20, weight: .bold)
        nameLabel.textColor = BiliColor.textPrimary
        signLabel.font = BiliFont.body(13)
        signLabel.textColor = BiliColor.textSecondary
        signLabel.numberOfLines = 2
        statsLabel.font = BiliFont.caption(12)
        statsLabel.textColor = BiliColor.textTertiary

        followButton.setTitle("关注", for: .normal)
        followButton.titleLabel?.font = BiliFont.body(13, weight: .semibold)
        followButton.setTitleColor(.white, for: .normal)
        followButton.backgroundColor = BiliColor.brand
        followButton.layer.cornerRadius = 15
        followButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16)
        followButton.addTarget(self, action: #selector(followTapped), for: .touchUpInside)

        [followingButton, followersButton].forEach {
            $0.titleLabel?.font = BiliFont.caption(12)
            $0.setTitleColor(BiliColor.textSecondary, for: .normal)
            $0.backgroundColor = BiliColor.bgElevated
            $0.layer.cornerRadius = 15
            $0.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        }
        followingButton.setTitle("关注列表", for: .normal)
        followingButton.addTarget(self, action: #selector(followingTapped), for: .touchUpInside)
        followersButton.setTitle("粉丝列表", for: .normal)
        followersButton.addTarget(self, action: #selector(followersTapped), for: .touchUpInside)

        addSubviews(avatarView, nameLabel, signLabel, statsLabel, followButton, followingButton, followersButton)
        avatarView.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(20)
            make.top.equalToSuperview().offset(24)
            make.width.height.equalTo(80)
        }
        nameLabel.snp.makeConstraints { make in
            make.leading.equalTo(avatarView.snp.trailing).offset(14)
            make.top.equalTo(avatarView).offset(2)
            make.trailing.equalToSuperview().offset(-20)
        }
        statsLabel.snp.makeConstraints { make in
            make.leading.equalTo(nameLabel)
            make.top.equalTo(nameLabel.snp.bottom).offset(6)
            make.trailing.equalToSuperview().offset(-20)
        }
        signLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(20)
            make.trailing.equalToSuperview().offset(-20)
            make.top.equalTo(avatarView.snp.bottom).offset(10)
        }
        followButton.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(20)
            make.top.equalTo(signLabel.snp.bottom).offset(12)
            make.height.equalTo(30)
            make.width.equalTo(82)
        }
        followingButton.snp.makeConstraints { make in
            make.leading.equalTo(followButton.snp.trailing).offset(8)
            make.centerY.equalTo(followButton)
            make.height.equalTo(30)
        }
        followersButton.snp.makeConstraints { make in
            make.leading.equalTo(followingButton.snp.trailing).offset(8)
            make.centerY.equalTo(followButton)
            make.height.equalTo(30)
            make.trailing.lessThanOrEqualToSuperview().offset(-20)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(profile: UserProfile) {
        nameLabel.text = profile.name
        signLabel.text = profile.sign
        statsLabel.text = "\(profile.following.compactText) 关注 · \(profile.fans.compactText) 粉丝 · Lv\(profile.level)"
        avatarView.setBiliImage(url: profile.faceURL, placeholder: UIImage(systemName: "person.crop.circle.fill"), targetSize: CGSize(width: 80, height: 80))
        updateFollowed(profile.isFollowed)
    }

    func updateFollowed(_ followed: Bool) {
        followButton.setTitle(followed ? "已关注" : "关注", for: .normal)
        followButton.backgroundColor = followed ? BiliColor.bgElevated : BiliColor.brand
        followButton.setTitleColor(followed ? BiliColor.textSecondary : .white, for: .normal)
    }

    @objc private func followTapped() {
        onFollow?()
    }

    @objc private func followingTapped() {
        onFollowing?()
    }

    @objc private func followersTapped() {
        onFollowers?()
    }
}
