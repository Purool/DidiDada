import UIKit
import SnapKit
import RxSwift
import AVKit
import Kingfisher

final class VideoDetailViewController: BaseViewController {
    private let bvid: String
    private let client = AppContext.shared.client
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let playerContainer = UIView()
    private let playerViewController = AVPlayerViewController()
    private let danmakuView = DanmakuOverlayView()
    private let danmakuService = DanmakuService()
    private let stateView = StateView()
    private let titleLabel = UILabel()
    private let statsLabel = UILabel()
    private let authorLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let actionStack = UIStackView()
    private let relatedStack = UIStackView()
    private let seasonTitleLabel = UILabel()
    private let seasonStack = UIStackView()
    private let commentsButton = UIButton(type: .system)
    private var player: AVPlayer?
    private var detail: VideoDetail?
    private var isLiked = false
    private var isDescriptionExpanded = false
    private var isDanmakuEnabled = true

    init(bvid: String) {
        self.bvid = bvid
        super.init(nibName: nil, bundle: nil)
        title = "视频详情"
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard isMovingFromParent || navigationController?.isBeingDismissed == true else { return }
        releasePlayer()
    }

    deinit {
        releasePlayer()
    }

    private func releasePlayer() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        playerViewController.player = nil
        player = nil
        danmakuView.clear()
    }

    override func setupUI() {
        navigationItem.largeTitleDisplayMode = .never
        scrollView.backgroundColor = BiliColor.bgBase
        scrollView.alwaysBounceVertical = true
        view.addSubviews(scrollView, stateView)
        scrollView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.onRetry = { [weak self] in
            self?.load()
        }

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.alignment = .fill
        contentStack.isLayoutMarginsRelativeArrangement = true
        contentStack.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 28, right: 16)
        scrollView.addSubview(contentStack)
        contentStack.snp.makeConstraints { make in
            make.edges.equalTo(scrollView.contentLayoutGuide)
            make.width.equalTo(scrollView.frameLayoutGuide)
        }

        playerContainer.backgroundColor = .black
        contentStack.addArrangedSubview(playerContainer)
        playerContainer.snp.makeConstraints { make in
            make.height.equalTo(view.snp.width).multipliedBy(9.0 / 16.0)
        }
        playerContainer.layoutMargins = .zero
        contentStack.setCustomSpacing(0, after: playerContainer)

        playerViewController.showsPlaybackControls = true
        playerViewController.videoGravity = .resizeAspect
        playerViewController.allowsPictureInPicturePlayback = true
        addChild(playerViewController)
        playerContainer.addSubview(playerViewController.view)
        playerViewController.view.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        playerViewController.didMove(toParent: self)
        playerContainer.addSubview(danmakuView)
        danmakuView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(playerDoubleTapped(_:)))
        doubleTap.numberOfTapsRequired = 2
        playerViewController.contentOverlayView?.addGestureRecognizer(doubleTap)
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "弹幕开", style: .plain, target: self, action: #selector(danmakuToggled))

        titleLabel.font = BiliFont.title(18, weight: .bold)
        titleLabel.textColor = BiliColor.textPrimary
        titleLabel.numberOfLines = 0
        contentStack.addArrangedSubview(titleLabel)

        statsLabel.font = BiliFont.caption(12)
        statsLabel.textColor = BiliColor.textTertiary
        contentStack.addArrangedSubview(statsLabel)

        authorLabel.font = BiliFont.body(14, weight: .semibold)
        authorLabel.textColor = BiliColor.textPrimary
        authorLabel.isUserInteractionEnabled = true
        authorLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(authorTapped)))
        contentStack.addArrangedSubview(authorLabel)

        actionStack.axis = .horizontal
        actionStack.distribution = .fillEqually
        actionStack.spacing = 8
        contentStack.addArrangedSubview(actionStack)
        makeActionButton(title: "点赞", icon: "hand.thumbsup", action: #selector(likeTapped))
        makeActionButton(title: "投币", icon: "bitcoinsign.circle", action: #selector(coinTapped))
        makeActionButton(title: "分享", icon: "square.and.arrow.up", action: #selector(shareTapped))
        makeActionButton(title: "收藏", icon: "star", action: #selector(favoriteTapped))
        makeActionButton(title: "稍后", icon: "clock", action: #selector(watchLaterTapped))

        descriptionLabel.font = BiliFont.body(14)
        descriptionLabel.textColor = BiliColor.textSecondary
        descriptionLabel.numberOfLines = 3
        descriptionLabel.isUserInteractionEnabled = true
        descriptionLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(descriptionTapped)))
        contentStack.addArrangedSubview(descriptionLabel)

        commentsButton.setTitle("查看全部评论", for: .normal)
        commentsButton.setTitleColor(BiliColor.brand, for: .normal)
        commentsButton.titleLabel?.font = BiliFont.body(14, weight: .semibold)
        commentsButton.contentHorizontalAlignment = .left
        commentsButton.addTarget(self, action: #selector(commentsTapped), for: .touchUpInside)
        contentStack.addArrangedSubview(commentsButton)

        seasonTitleLabel.font = BiliFont.title(16, weight: .bold)
        seasonTitleLabel.textColor = BiliColor.textPrimary
        seasonTitleLabel.isHidden = true
        contentStack.addArrangedSubview(seasonTitleLabel)

        seasonStack.axis = .vertical
        seasonStack.spacing = 12
        seasonStack.isHidden = true
        contentStack.addArrangedSubview(seasonStack)

        let relatedTitle = UILabel()
        relatedTitle.text = "相关推荐"
        relatedTitle.font = BiliFont.title(16, weight: .bold)
        relatedTitle.textColor = BiliColor.textPrimary
        contentStack.addArrangedSubview(relatedTitle)

        relatedStack.axis = .vertical
        relatedStack.spacing = 12
        contentStack.addArrangedSubview(relatedStack)

        load()
    }

    private func makeActionButton(title: String, icon: String, action: Selector) {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: icon), for: .normal)
        button.setTitle(" \(title)", for: .normal)
        button.titleLabel?.font = BiliFont.body(12, weight: .medium)
        button.tintColor = BiliColor.textSecondary
        button.setTitleColor(BiliColor.textSecondary, for: .normal)
        button.backgroundColor = BiliColor.bgElevated
        button.layer.cornerRadius = 8
        button.heightAnchor.constraint(equalToConstant: 38).isActive = true
        button.addTarget(self, action: action, for: .touchUpInside)
        actionStack.addArrangedSubview(button)
    }

    private func load() {
        stateView.show(.loading)
        let detailRequest: Single<VideoDetailDataDTO> = client.request(.videoDetail(bvid: bvid))
        detailRequest
            .flatMap { [weak self] detail -> Single<(VideoDetail, PlayURLDataDTO)> in
                guard let self else { return Single.error(BiliError.unknown) }
                guard let cid = detail.pages?.first?.cid?.wrappedValue, cid > 0 else {
                    return Single.error(BiliError.noData)
                }
                let mapped = VideoDetail(
                    bvid: detail.bvid ?? self.bvid,
                    title: detail.title ?? "视频",
                    coverURL: VideoMapper.url(from: detail.pic),
                    desc: detail.desc ?? "",
                    ownerName: detail.owner?.name ?? "未知 UP 主",
                    ownerFaceURL: VideoMapper.url(from: detail.owner?.face),
                    ownerMid: Int64(detail.owner?.mid?.wrappedValue ?? 0),
                    viewCount: detail.stat?.view?.wrappedValue ?? 0,
                    danmakuCount: detail.stat?.danmaku?.wrappedValue ?? 0,
                    likeCount: detail.stat?.like?.wrappedValue ?? 0,
                    coinCount: detail.stat?.coin?.wrappedValue ?? 0,
                    favoriteCount: detail.stat?.favorite?.wrappedValue ?? 0,
                    shareCount: detail.stat?.share?.wrappedValue ?? 0,
                    pubdate: detail.pubdate?.wrappedValue ?? 0,
                    duration: detail.duration?.wrappedValue ?? 0,
                    pages: (detail.pages ?? []).map {
                        VideoPage(
                            cid: Int64($0.cid?.wrappedValue ?? 0),
                            page: $0.page?.wrappedValue ?? 0,
                            part: $0.part ?? "",
                            duration: $0.duration?.wrappedValue ?? 0
                        )
                    },
                    seasonTitle: detail.ugcSeason?.title ?? "",
                    seasonVideos: (detail.ugcSeason?.sections ?? []).flatMap { $0.episodes ?? [] }.compactMap { ep in
                        guard let bvid = ep.bvid ?? ep.arc?.bvid, !bvid.isEmpty else { return nil }
                        return VideoItem(
                            bvid: bvid,
                            title: ep.title ?? ep.arc?.title ?? "加载失败",
                            coverURL: VideoMapper.url(from: ep.arc?.pic),
                            upName: detail.owner?.name ?? "未知 UP 主",
                            viewCount: ep.arc?.stat?.view?.wrappedValue ?? 0,
                            danmakuCount: ep.arc?.stat?.danmaku?.wrappedValue ?? 0,
                            duration: ep.arc?.duration.map { VideoMapper.secondsText($0.wrappedValue) } ?? ""
                        )
                    }
                )
                return self.client.request(.playURL(bvid: self.bvid, cid: Int64(cid), qn: 64))
                    .map { (mapped, $0) }
            }
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] detail, playURL in
                guard let self else { return }
                self.detail = detail
                self.render(detail)
                let urlString = playURL.durl?.first?.url
                    ?? playURL.dash?.video?.first?.baseURL
                guard let urlString, let url = URL(string: urlString) else {
                    self.stateView.show(.error("没有可用的播放地址"))
                    return
                }
                self.stateView.hide()
                self.preparePlayer(url: url)
                self.loadDanmaku(cid: detail.firstCID)
                self.loadRelated()
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.stateView.show(.error((error as? BiliError)?.errorDescription ?? "加载失败"))
            })
            .disposed(by: disposeBag)
    }

    private func render(_ detail: VideoDetail) {
        titleLabel.text = detail.title
        statsLabel.text = "\(detail.viewCount.compactText) 播放 · \(detail.danmakuCount.compactText) 弹幕 · \(detail.duration > 0 ? VideoMapper.secondsText(detail.duration) : "")"
        authorLabel.text = detail.ownerName
        descriptionLabel.text = detail.desc.isEmpty ? "暂无简介" : detail.desc
        commentsButton.setTitle("查看全部评论", for: .normal)

        seasonStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let hasSeason = !detail.seasonVideos.isEmpty
        seasonTitleLabel.isHidden = !hasSeason
        seasonStack.isHidden = !hasSeason
        if hasSeason {
            seasonTitleLabel.text = detail.seasonTitle.isEmpty ? "合集" : "合集 · \(detail.seasonTitle)"
            for video in detail.seasonVideos.prefix(8) {
                let row = RelatedVideoView(video: video)
                row.onTap = { [weak self] in
                    self?.navigationController?.pushViewController(VideoDetailViewController(bvid: video.bvid), animated: true)
                }
                seasonStack.addArrangedSubview(row)
            }
        }
    }

    private func preparePlayer(url: URL) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        let asset = AVURLAsset(url: url, options: [
            "AVURLAssetHTTPHeaderFieldsKey": [
                "Referer": "https://www.bilibili.com/video/\(bvid)/",
                "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0 Mobile/15E148 Safari/604.1"
            ]
        ])
        let item = AVPlayerItem(asset: asset)
        let player = AVPlayer(playerItem: item)
        playerViewController.player = player
        self.player = player
        danmakuView.attach(player: player)
        player.play()
    }

    private func loadDanmaku(cid: Int64?) {
        guard let cid else { return }
        danmakuService.load(cid: cid)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] items in
                self?.danmakuView.set(items: items)
            })
            .disposed(by: disposeBag)
    }

    @objc private func playerDoubleTapped(_ gesture: UITapGestureRecognizer) {
        guard let player else { return }
        let forward = gesture.location(in: gesture.view).x >= (gesture.view?.bounds.midX ?? 0)
        let current = player.currentTime().seconds
        let target = current + (forward ? 10 : -10)
        let duration = player.currentItem?.duration.seconds ?? 0
        let bounded = max(0, duration.isFinite && duration > 0 ? min(target, duration) : target)
        player.seek(to: CMTime(seconds: bounded, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        showToast(forward ? "前进 10 秒" : "后退 10 秒")
    }

    @objc private func danmakuToggled() {
        isDanmakuEnabled.toggle()
        danmakuView.isEnabled = isDanmakuEnabled
        navigationItem.rightBarButtonItem?.title = isDanmakuEnabled ? "弹幕开" : "弹幕关"
    }

    private func loadRelated() {
        let relatedRequest: Single<[RecommendItemDTO]> = client.request(.related(bvid: bvid))
        relatedRequest
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] items in
                guard let self else { return }
                self.relatedStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
                let videos = items.compactMap { VideoMapper.video(from: $0) }.prefix(4)
                for video in videos {
                    let row = RelatedVideoView(video: video)
                    row.onTap = { [weak self] in
                        self?.navigationController?.pushViewController(VideoDetailViewController(bvid: video.bvid), animated: true)
                    }
                    self.relatedStack.addArrangedSubview(row)
                }
            })
            .disposed(by: disposeBag)
    }

    @objc private func likeTapped() {
        guard requireLogin() else { return }
        let target = !isLiked
        client.like(bvid: bvid, like: target)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] in
                self?.isLiked = target
                self?.showToast(target ? "已点赞" : "已取消点赞")
            }, onFailure: { [weak self] error in
                self?.showError(error)
            })
            .disposed(by: disposeBag)
    }

    @objc private func coinTapped() {
        guard requireLogin() else { return }
        client.coin(bvid: bvid, count: 1, selectLike: true)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] in
                self?.showToast("投币成功")
            }, onFailure: { [weak self] error in
                self?.showError(error)
            })
            .disposed(by: disposeBag)
    }

    @objc private func shareTapped() {
        let text = "\(titleLabel.text ?? "视频") https://www.bilibili.com/video/\(bvid)"
        let activity = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        present(activity, animated: true)
    }

    @objc private func watchLaterTapped() {
        guard requireLogin() else { return }
        AppContext.shared.p1Service.addWatchLater(bvid: bvid)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] in
                self?.showToast("已加入稍后再看")
            }, onFailure: { [weak self] error in
                self?.showError(error)
            })
            .disposed(by: disposeBag)
    }

    @objc private func favoriteTapped() {
        guard requireLogin() else { return }
        guard let mid = Int64(AppContext.shared.cookieStore.dedeUserID), mid > 0 else { return }
        showToast("正在加载收藏夹…")
        AppContext.shared.p1Service.favoriteFolders(upMid: mid)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] folders in
                guard let self else { return }
                guard !folders.isEmpty else {
                    self.showToast("还没有收藏夹，请先在网页端创建")
                    return
                }
                let sheet = UIAlertController(title: "收藏到", message: nil, preferredStyle: .actionSheet)
                let aid = bv2av(self.bvid)
                for folder in folders {
                    sheet.addAction(UIAlertAction(title: "\(folder.title)（\(folder.mediaCount)）", style: .default) { [weak self] _ in
                        guard let self else { return }
                        AppContext.shared.p1Service.addFavorite(aid: aid, mediaID: folder.id)
                            .observe(on: MainScheduler.instance)
                            .subscribe(onSuccess: { [weak self] in
                                self?.showToast("已收藏到「\(folder.title)」")
                            }, onFailure: { [weak self] error in
                                self?.showError(error)
                            })
                            .disposed(by: self.disposeBag)
                    })
                }
                sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
                self.present(sheet, animated: true)
            }, onFailure: { [weak self] error in
                self?.showError(error)
            })
            .disposed(by: disposeBag)
    }

    @objc private func authorTapped() {
        guard let mid = detail?.ownerMid, mid > 0 else { return }
        AppRouter.shared.push(.user(mid: mid))
    }

    @objc private func commentsTapped() {
        AppRouter.shared.push(.comments(oid: bvid, type: 1))
    }

    @objc private func descriptionTapped() {
        isDescriptionExpanded.toggle()
        descriptionLabel.numberOfLines = isDescriptionExpanded ? 0 : 3
    }

    private func requireLogin() -> Bool {
        guard AppContext.shared.cookieStore.isLoggedIn else {
            AppRouter.shared.presentLogin(from: self)
            return false
        }
        return true
    }
}

final class RelatedVideoView: UIView {
    var onTap: (() -> Void)?
    private let cover = UIImageView()
    private let titleLabel = UILabel()
    private let upLabel = UILabel()

    init(video: VideoItem) {
        super.init(frame: .zero)
        backgroundColor = .clear
        cover.contentMode = .scaleAspectFill
        cover.clipsToBounds = true
        cover.layer.cornerRadius = 6
        cover.backgroundColor = BiliColor.skeleton
        cover.setBiliImage(url: video.coverURL, targetSize: CGSize(width: 130, height: 73))
        titleLabel.text = video.title
        titleLabel.font = BiliFont.body(13, weight: .medium)
        titleLabel.textColor = BiliColor.textPrimary
        titleLabel.numberOfLines = 2
        upLabel.text = video.upName
        upLabel.font = BiliFont.caption(11)
        upLabel.textColor = BiliColor.textTertiary

        addSubviews(cover, titleLabel, upLabel)
        cover.snp.makeConstraints { make in
            make.leading.centerY.equalToSuperview()
            make.width.equalTo(130)
            make.height.equalTo(73)
        }
        titleLabel.snp.makeConstraints { make in
            make.leading.equalTo(cover.snp.trailing).offset(10)
            make.top.equalToSuperview().offset(2)
            make.trailing.equalToSuperview()
        }
        upLabel.snp.makeConstraints { make in
            make.leading.equalTo(titleLabel)
            make.top.equalTo(titleLabel.snp.bottom).offset(4)
            make.trailing.equalToSuperview()
        }
        heightAnchor.constraint(greaterThanOrEqualToConstant: 74).isActive = true
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func tapped() { onTap?() }
}
