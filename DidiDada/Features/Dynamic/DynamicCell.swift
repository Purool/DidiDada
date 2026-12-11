import UIKit
import SnapKit
import Kingfisher

final class DynamicCell: UITableViewCell {
    static let reuseID = "DynamicCell"

    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let timeLabel = UILabel()
    private let contentLabel = UILabel()
    private let imageContainer = UIView()
    private let postImageView = UIImageView()
    private let moreLabel = UILabel()
    private let videoContainer = UIView()
    private let videoCover = UIImageView()
    private let videoTitle = UILabel()
    private let videoUp = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = BiliColor.bgCard
        selectionStyle = .none
        contentView.backgroundColor = BiliColor.bgCard

        avatarView.contentMode = .scaleAspectFill
        avatarView.clipsToBounds = true
        avatarView.layer.cornerRadius = 18
        avatarView.backgroundColor = BiliColor.skeleton

        nameLabel.font = BiliFont.body(14, weight: .semibold)
        nameLabel.textColor = BiliColor.textPrimary

        timeLabel.font = BiliFont.caption(11)
        timeLabel.textColor = BiliColor.textTertiary

        contentLabel.font = BiliFont.body(14)
        contentLabel.textColor = BiliColor.textPrimary
        contentLabel.numberOfLines = 0

        imageContainer.layer.cornerRadius = 8
        imageContainer.clipsToBounds = true
        imageContainer.backgroundColor = BiliColor.skeleton

        postImageView.contentMode = .scaleAspectFill
        postImageView.clipsToBounds = true

        moreLabel.font = BiliFont.caption(12, weight: .semibold)
        moreLabel.textColor = .white
        moreLabel.textAlignment = .center
        moreLabel.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        moreLabel.layer.cornerRadius = 4
        moreLabel.layer.masksToBounds = true

        videoContainer.backgroundColor = BiliColor.bgElevated
        videoContainer.layer.cornerRadius = 8
        videoContainer.clipsToBounds = true
        videoCover.contentMode = .scaleAspectFill
        videoCover.clipsToBounds = true
        videoCover.layer.cornerRadius = 6
        videoCover.backgroundColor = BiliColor.skeleton
        videoTitle.font = BiliFont.body(13, weight: .medium)
        videoTitle.textColor = BiliColor.textPrimary
        videoTitle.numberOfLines = 2
        videoUp.font = BiliFont.caption(11)
        videoUp.textColor = BiliColor.textTertiary

        let nameStack = UIStackView(arrangedSubviews: [nameLabel, timeLabel])
        nameStack.axis = .vertical
        nameStack.spacing = 2
        let header = UIStackView(arrangedSubviews: [avatarView, nameStack])
        header.axis = .horizontal
        header.spacing = 10
        header.alignment = .center

        let stack = UIStackView(arrangedSubviews: [header, contentLabel, imageContainer, videoContainer])
        stack.axis = .vertical
        stack.spacing = 8
        contentView.addSubview(stack)
        stack.snp.makeConstraints { make in
            make.top.equalToSuperview().offset(12)
            make.leading.equalToSuperview().offset(16)
            make.trailing.equalToSuperview().offset(-16)
            make.bottom.equalToSuperview().offset(-12).priority(999)
        }

        avatarView.snp.makeConstraints { make in
            make.width.height.equalTo(36)
        }
        imageContainer.heightAnchor.constraint(equalToConstant: 180).isActive = true
        imageContainer.addSubviews(postImageView, moreLabel)
        postImageView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        moreLabel.snp.makeConstraints { make in
            make.trailing.equalToSuperview().offset(-8)
            make.bottom.equalToSuperview().offset(-8)
            make.height.equalTo(22)
            make.width.greaterThanOrEqualTo(34)
        }

        videoContainer.addSubviews(videoCover, videoTitle, videoUp)
        videoCover.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(6)
            make.top.bottom.equalToSuperview().inset(6)
            make.width.equalTo(112)
        }
        videoTitle.snp.makeConstraints { make in
            make.leading.equalTo(videoCover.snp.trailing).offset(8)
            make.top.equalToSuperview().offset(8)
            make.trailing.equalToSuperview().offset(-8)
        }
        videoUp.snp.makeConstraints { make in
            make.leading.equalTo(videoTitle)
            make.trailing.equalTo(videoTitle)
            make.bottom.equalToSuperview().offset(-8)
        }
        videoContainer.snp.makeConstraints { make in
            make.height.equalTo(80)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with item: DynamicItem) {
        avatarView.setBiliImage(url: item.avatarURL, targetSize: CGSize(width: 36, height: 36))
        nameLabel.text = item.author
        timeLabel.text = item.timeText
        contentLabel.text = item.text
        contentLabel.isHidden = item.text.isEmpty

        if let first = item.imageURLs.first {
            imageContainer.isHidden = false
            postImageView.setBiliImage(url: first, targetSize: CGSize(width: 400, height: 220))
            if item.imageURLs.count > 1 {
                moreLabel.isHidden = false
                moreLabel.text = "+\(item.imageURLs.count - 1)"
            } else {
                moreLabel.isHidden = true
            }
        } else {
            imageContainer.isHidden = true
        }

        if let video = item.video {
            videoContainer.isHidden = false
            videoCover.setBiliImage(url: video.coverURL, targetSize: CGSize(width: 112, height: 63))
            videoTitle.text = video.title
            videoUp.text = video.upName
        } else {
            videoContainer.isHidden = true
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        avatarView.kf.cancelDownloadTask()
        postImageView.kf.cancelDownloadTask()
        videoCover.kf.cancelDownloadTask()
        avatarView.image = nil
        postImageView.image = nil
        videoCover.image = nil
    }
}
