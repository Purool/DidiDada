import UIKit
import SnapKit

final class VideoCardCell: UICollectionViewCell {
    static let reuseID = "VideoCardCell"

    private let coverView = UIImageView()
    private let durationLabel = UILabel()
    private let rankLabel = UILabel()
    private let titleLabel = UILabel()
    private let upLabel = UILabel()
    private let statLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = BiliColor.bgCard
        contentView.layer.cornerRadius = 10
        contentView.layer.masksToBounds = true

        coverView.contentMode = .scaleAspectFill
        coverView.clipsToBounds = true
        coverView.backgroundColor = BiliColor.skeleton

        durationLabel.font = BiliFont.caption(11)
        durationLabel.textColor = .white
        durationLabel.textAlignment = .center
        durationLabel.backgroundColor = UIColor.black.withAlphaComponent(0.62)
        durationLabel.layer.cornerRadius = 3
        durationLabel.layer.masksToBounds = true

        rankLabel.font = BiliFont.number(13, weight: .bold)
        rankLabel.textColor = .white
        rankLabel.textAlignment = .center
        rankLabel.backgroundColor = BiliColor.brand
        rankLabel.layer.cornerRadius = 4
        rankLabel.layer.masksToBounds = true
        rankLabel.isHidden = true

        titleLabel.font = BiliFont.body(14, weight: .medium)
        titleLabel.textColor = BiliColor.textPrimary
        titleLabel.numberOfLines = 2

        upLabel.font = BiliFont.caption(11)
        upLabel.textColor = BiliColor.textTertiary
        upLabel.numberOfLines = 1

        statLabel.font = BiliFont.caption(11)
        statLabel.textColor = BiliColor.textTertiary
        statLabel.numberOfLines = 1

        contentView.addSubviews(coverView, durationLabel, rankLabel, titleLabel, upLabel, statLabel)
        layout()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func layout() {
        coverView.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.height.equalTo(coverView.snp.width).multipliedBy(0.5625)
        }
        durationLabel.snp.makeConstraints { make in
            make.trailing.equalTo(coverView).offset(-6)
            make.bottom.equalTo(coverView).offset(-6)
            make.height.equalTo(16)
            make.width.greaterThanOrEqualTo(34)
        }
        rankLabel.snp.makeConstraints { make in
            make.leading.top.equalTo(coverView).offset(6)
            make.height.equalTo(20)
            make.width.greaterThanOrEqualTo(24)
        }
        titleLabel.snp.makeConstraints { make in
            make.top.equalTo(coverView.snp.bottom).offset(8)
            make.leading.trailing.equalToSuperview().inset(8)
        }
        upLabel.snp.makeConstraints { make in
            make.top.equalTo(titleLabel.snp.bottom).offset(5)
            make.leading.trailing.equalToSuperview().inset(8)
        }
        statLabel.snp.makeConstraints { make in
            make.top.equalTo(upLabel.snp.bottom).offset(3)
            make.leading.trailing.equalToSuperview().inset(8)
            make.bottom.equalToSuperview().offset(-8).priority(999)
        }
    }

    func configure(with item: VideoItem) {
        coverView.setBiliImage(url: item.coverURL, targetSize: CGSize(width: 220, height: 124))
        titleLabel.text = item.title
        upLabel.text = item.upName
        durationLabel.text = item.duration
        durationLabel.isHidden = item.duration.isEmpty
        statLabel.text = "\(item.viewCount.compactText) 播放 · \(item.danmakuCount.compactText) 弹幕"
        if let rank = item.rank {
            rankLabel.isHidden = false
            rankLabel.text = "\(rank)"
        } else {
            rankLabel.isHidden = true
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        coverView.kf.cancelDownloadTask()
        coverView.image = nil
    }
}

final class VideoRowCell: UITableViewCell {
    static let reuseID = "VideoRowCell"

    private let coverView = UIImageView()
    private let titleLabel = UILabel()
    private let metaLabel = UILabel()
    private let rankLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = BiliColor.bgCard
        selectionStyle = .none

        coverView.contentMode = .scaleAspectFill
        coverView.clipsToBounds = true
        coverView.layer.cornerRadius = 6
        coverView.backgroundColor = BiliColor.skeleton

        titleLabel.font = BiliFont.body(14, weight: .medium)
        titleLabel.textColor = BiliColor.textPrimary
        titleLabel.numberOfLines = 2

        metaLabel.font = BiliFont.caption(11)
        metaLabel.textColor = BiliColor.textTertiary

        rankLabel.font = BiliFont.number(12, weight: .bold)
        rankLabel.textColor = BiliColor.brand
        rankLabel.textAlignment = .center
        rankLabel.isHidden = true

        contentView.addSubviews(coverView, titleLabel, metaLabel, rankLabel)
        coverView.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(38)
            make.centerY.equalToSuperview()
            make.width.equalTo(126)
            make.height.equalTo(71)
        }
        titleLabel.snp.makeConstraints { make in
            make.leading.equalTo(coverView.snp.trailing).offset(10)
            make.trailing.equalToSuperview().offset(-16)
            make.top.equalTo(coverView).offset(2)
        }
        metaLabel.snp.makeConstraints { make in
            make.leading.equalTo(titleLabel)
            make.trailing.equalTo(titleLabel)
            make.top.equalTo(titleLabel.snp.bottom).offset(6)
        }
        rankLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(6)
            make.centerY.equalTo(coverView)
            make.width.equalTo(24)
        }
        contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 95).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with item: VideoItem) {
        coverView.setBiliImage(url: item.coverURL, targetSize: CGSize(width: 130, height: 73))
        titleLabel.text = item.title
        metaLabel.text = "\(item.upName) · \(item.viewCount.compactText) 播放"
        if let rank = item.rank {
            rankLabel.isHidden = false
            rankLabel.text = "\(rank)"
        } else {
            rankLabel.isHidden = true
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        coverView.kf.cancelDownloadTask()
        coverView.image = nil
    }
}

final class UserCell: UITableViewCell {
    static let reuseID = "UserCell"

    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let metaLabel = UILabel()
    private let signLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = BiliColor.bgCard
        selectionStyle = .none

        avatarView.contentMode = .scaleAspectFill
        avatarView.clipsToBounds = true
        avatarView.layer.cornerRadius = 24
        avatarView.backgroundColor = BiliColor.skeleton

        nameLabel.font = BiliFont.body(15, weight: .semibold)
        nameLabel.textColor = BiliColor.textPrimary

        metaLabel.font = BiliFont.caption(11)
        metaLabel.textColor = BiliColor.textTertiary

        signLabel.font = BiliFont.caption(12)
        signLabel.textColor = BiliColor.textSecondary
        signLabel.numberOfLines = 1

        contentView.addSubviews(avatarView, nameLabel, metaLabel, signLabel)
        avatarView.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(16)
            make.centerY.equalToSuperview()
            make.width.height.equalTo(48)
        }
        nameLabel.snp.makeConstraints { make in
            make.leading.equalTo(avatarView.snp.trailing).offset(12)
            make.top.equalToSuperview().offset(12)
            make.trailing.equalToSuperview().offset(-16)
        }
        metaLabel.snp.makeConstraints { make in
            make.leading.equalTo(nameLabel)
            make.top.equalTo(nameLabel.snp.bottom).offset(3)
            make.trailing.equalToSuperview().offset(-16)
        }
        signLabel.snp.makeConstraints { make in
            make.leading.equalTo(nameLabel)
            make.top.equalTo(metaLabel.snp.bottom).offset(3)
            make.trailing.equalToSuperview().offset(-16)
            make.bottom.lessThanOrEqualToSuperview().offset(-10)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with item: UserItem, metaText: String? = nil) {
        avatarView.setBiliImage(url: item.faceURL, targetSize: CGSize(width: 48, height: 48))
        nameLabel.text = item.name
        metaLabel.text = metaText ?? "\(item.fans.compactText) 粉丝 · \(item.videoCount) 投稿"
        signLabel.text = item.sign
        signLabel.isHidden = item.sign.isEmpty
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        avatarView.kf.cancelDownloadTask()
        avatarView.image = nil
    }
}
