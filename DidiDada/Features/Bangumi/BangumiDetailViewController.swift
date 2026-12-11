import UIKit
import SnapKit
import RxSwift
import AVKit

final class BangumiDetailViewController: BaseViewController {
    private let seasonID: Int64
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stateView = StateView()
    private let headerView = BangumiHeaderView()
    private var detail: BangumiDetail?
    private var episodes: [BangumiEpisode] = []
    private var player: AVPlayer?

    init(seasonID: Int64) {
        self.seasonID = seasonID
        super.init(nibName: nil, bundle: nil)
        title = "番剧"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setupUI() {
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.rowHeight = 64
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(BangumiEpisodeCell.self, forCellReuseIdentifier: BangumiEpisodeCell.reuseID)
        tableView.tableHeaderView = headerView
        headerView.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 210)

        view.addSubviews(tableView, stateView)
        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.onRetry = { [weak self] in self?.load() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = tableView.tableHeaderView else { return }
        let target = CGSize(width: tableView.bounds.width, height: 210)
        if header.frame.size != target {
            header.frame = CGRect(origin: .zero, size: target)
            tableView.tableHeaderView = header
        }
    }

    override func bindViewModel() {
        load()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent || navigationController?.isBeingDismissed == true {
            player?.pause()
            player = nil
        }
    }

    private func load() {
        stateView.show(.loading)
        AppContext.shared.p1Service.bangumiDetail(seasonID: seasonID)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] detail in
                guard let self else { return }
                self.detail = detail
                self.episodes = detail.episodes
                self.headerView.configure(with: detail)
                self.tableView.reloadData()
                self.stateView.hide()
                if detail.episodes.isEmpty {
                    self.stateView.show(.empty("暂无分集"))
                }
            }, onFailure: { [weak self] error in
                self?.stateView.show(.error((error as? BiliError)?.errorDescription ?? "番剧加载失败"))
            })
            .disposed(by: disposeBag)
    }

    private func play(_ episode: BangumiEpisode) {
        stateView.show(.loading)
        AppContext.shared.p1Service.bangumiPlayURL(epID: episode.epid)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] url in
                guard let self else { return }
                self.stateView.hide()
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
                try? AVAudioSession.sharedInstance().setActive(true)
                let asset = AVURLAsset(url: url, options: [
                    "AVURLAssetHTTPHeaderFieldsKey": [
                        "Referer": "https://www.bilibili.com/bangumi/play/ep\(episode.epid)",
                        "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0 Mobile/15E148 Safari/604.1"
                    ]
                ])
                let player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
                self.player = player
                let playerVC = AVPlayerViewController()
                playerVC.player = player
                playerVC.modalPresentationStyle = .fullScreen
                self.present(playerVC, animated: true) {
                    player.play()
                }
            }, onFailure: { [weak self] error in
                self?.stateView.hide()
                self?.showError(error)
            })
            .disposed(by: disposeBag)
    }
}

extension BangumiDetailViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        episodes.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: BangumiEpisodeCell.reuseID, for: indexPath) as! BangumiEpisodeCell
        cell.configure(with: episodes[indexPath.row], index: indexPath.row + 1)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        play(episodes[indexPath.row])
    }
}

final class BangumiHeaderView: UIView {
    private let coverView = UIImageView()
    private let titleLabel = UILabel()
    private let metaLabel = UILabel()
    private let scoreLabel = UILabel()
    private let descLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = BiliColor.bgBase

        coverView.contentMode = .scaleAspectFill
        coverView.clipsToBounds = true
        coverView.layer.cornerRadius = 8
        coverView.backgroundColor = BiliColor.skeleton

        titleLabel.font = BiliFont.title(19, weight: .bold)
        titleLabel.textColor = BiliColor.textPrimary
        titleLabel.numberOfLines = 2

        metaLabel.font = BiliFont.caption(12)
        metaLabel.textColor = BiliColor.textTertiary
        metaLabel.numberOfLines = 1

        scoreLabel.font = BiliFont.number(16, weight: .bold)
        scoreLabel.textColor = BiliColor.brand

        descLabel.font = BiliFont.body(13)
        descLabel.textColor = BiliColor.textSecondary
        descLabel.numberOfLines = 4

        addSubviews(coverView, titleLabel, metaLabel, scoreLabel, descLabel)
        coverView.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(16)
            make.top.equalToSuperview().offset(12)
            make.width.equalTo(90)
            make.height.equalTo(120)
        }
        titleLabel.snp.makeConstraints { make in
            make.leading.equalTo(coverView.snp.trailing).offset(14)
            make.top.equalTo(coverView).offset(4)
            make.trailing.equalToSuperview().offset(-16)
        }
        scoreLabel.snp.makeConstraints { make in
            make.leading.equalTo(titleLabel)
            make.top.equalTo(titleLabel.snp.bottom).offset(8)
        }
        metaLabel.snp.makeConstraints { make in
            make.leading.equalTo(scoreLabel.snp.trailing).offset(10)
            make.centerY.equalTo(scoreLabel)
            make.trailing.equalToSuperview().offset(-16)
        }
        descLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(16)
            make.trailing.equalToSuperview().offset(-16)
            make.top.equalTo(coverView.snp.bottom).offset(12)
            make.bottom.lessThanOrEqualToSuperview().offset(-8)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with detail: BangumiDetail) {
        coverView.setBiliImage(url: detail.coverURL, targetSize: CGSize(width: 120, height: 160))
        titleLabel.text = detail.title
        scoreLabel.text = detail.score > 0 ? String(format: "%.1f 分", detail.score) : ""
        metaLabel.text = [detail.styles, detail.areas].filter { !$0.isEmpty }.joined(separator: " · ")
        descLabel.text = detail.evaluate
    }
}

final class BangumiEpisodeCell: UITableViewCell {
    static let reuseID = "BangumiEpisodeCell"

    private let indexLabel = UILabel()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = BiliColor.bgCard
        selectionStyle = .none

        indexLabel.font = BiliFont.number(13, weight: .bold)
        indexLabel.textColor = BiliColor.brand
        indexLabel.textAlignment = .center

        titleLabel.font = BiliFont.body(14, weight: .medium)
        titleLabel.textColor = BiliColor.textPrimary
        titleLabel.numberOfLines = 1

        subtitleLabel.font = BiliFont.caption(11)
        subtitleLabel.textColor = BiliColor.textTertiary
        subtitleLabel.numberOfLines = 1

        contentView.addSubviews(indexLabel, titleLabel, subtitleLabel)
        indexLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(16)
            make.centerY.equalTo(titleLabel)
            make.width.equalTo(34)
        }
        titleLabel.snp.makeConstraints { make in
            make.leading.equalTo(indexLabel.snp.trailing).offset(8)
            make.trailing.equalToSuperview().offset(-16)
            make.top.equalToSuperview().offset(12)
        }
        subtitleLabel.snp.makeConstraints { make in
            make.leading.equalTo(titleLabel)
            make.trailing.equalTo(titleLabel)
            make.top.equalTo(titleLabel.snp.bottom).offset(3)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with episode: BangumiEpisode, index: Int) {
        indexLabel.text = "\(index)"
        titleLabel.text = episode.title
        subtitleLabel.text = episode.longTitle
        subtitleLabel.isHidden = episode.longTitle.isEmpty
    }
}
