import UIKit
import SnapKit
import RxSwift
import Kingfisher

final class CommentsViewController: BaseViewController {
    private let oid: String
    private let type: Int
    private let client = AppContext.shared.client
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stateView = StateView()
    private let refreshController = RefreshController()
    private let inputBar = UIView()
    private let textField = UITextField()
    private let sendButton = UIButton(type: .system)
    private var bottomConstraint: Constraint!
    private var dataSource: UITableViewDiffableDataSource<Int, CommentItem>!
    private var comments: [CommentItem] = []
    private var page = 1
    private var isLoading = false
    private var endReached = false
    private var seen = Set<Int64>()

    init(oid: String, type: Int) {
        self.oid = oid
        self.type = type
        super.init(nibName: nil, bundle: nil)
        title = "评论"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var resolvedOID: String {
        if type == 1, Int(oid) == nil {
            let avid = bv2av(oid)
            return avid > 0 ? String(avid) : oid
        }
        return oid
    }

    override func setupUI() {
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 110
        tableView.register(CommentCell.self, forCellReuseIdentifier: CommentCell.reuseID)
        tableView.delegate = self

        inputBar.backgroundColor = BiliColor.bgCard
        textField.backgroundColor = BiliColor.bgElevated
        textField.textColor = BiliColor.textPrimary
        textField.font = BiliFont.body(14)
        textField.placeholder = "发一条评论…"
        textField.layer.cornerRadius = 18
        textField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        textField.leftViewMode = .always
        textField.returnKeyType = .send
        textField.delegate = self
        sendButton.setTitle("发送", for: .normal)
        sendButton.titleLabel?.font = BiliFont.body(14, weight: .semibold)
        sendButton.setTitleColor(BiliColor.brand, for: .normal)
        sendButton.addTarget(self, action: #selector(sendComment), for: .touchUpInside)
        inputBar.addSubviews(textField, sendButton)

        view.addSubviews(tableView, stateView, inputBar)
        inputBar.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.height.equalTo(56)
            bottomConstraint = make.bottom.equalTo(view.safeAreaLayoutGuide.snp.bottom).constraint
        }
        tableView.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(inputBar.snp.top)
        }
        stateView.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(inputBar.snp.top)
        }
        textField.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(12)
            make.centerY.equalToSuperview()
            make.height.equalTo(36)
            make.trailing.equalTo(sendButton.snp.leading).offset(-8)
        }
        sendButton.snp.makeConstraints { make in
            make.trailing.equalToSuperview().offset(-12)
            make.centerY.equalToSuperview()
            make.width.equalTo(48)
        }
        stateView.onRetry = { [weak self] in
            self?.load(reset: true)
        }
        refreshController.attach(to: tableView)
        refreshController.onRefresh = { [weak self] in
            self?.load(reset: true)
        }

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChange(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide), name: UIResponder.keyboardWillHideNotification, object: nil)

        dataSource = UITableViewDiffableDataSource<Int, CommentItem>(tableView: tableView) { tableView, indexPath, item in
            let cell = tableView.dequeueReusableCell(withIdentifier: CommentCell.reuseID, for: indexPath) as! CommentCell
            cell.configure(with: item)
            return cell
        }
    }

    override func bindViewModel() {
        load(reset: true)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func sendComment() {
        guard AppContext.shared.cookieStore.isLoggedIn else {
            AppRouter.shared.presentLogin(from: self)
            return
        }
        guard let text = textField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return }
        sendButton.isEnabled = false
        client.sendComment(oid: resolvedOID, type: type, message: text)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] in
                guard let self else { return }
                self.sendButton.isEnabled = true
                self.textField.text = nil
                self.textField.resignFirstResponder()
                self.showToast("评论已发送")
                self.load(reset: true)
            }, onFailure: { [weak self] error in
                self?.sendButton.isEnabled = true
                self?.showError(error)
            })
            .disposed(by: disposeBag)
    }

    @objc private func keyboardWillChange(_ notification: Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let height = max(0, view.bounds.maxY - frame.minY)
        bottomConstraint.update(offset: -height)
        UIView.animate(withDuration: 0.25) { self.view.layoutIfNeeded() }
    }

    @objc private func keyboardWillHide() {
        bottomConstraint.update(offset: 0)
        UIView.animate(withDuration: 0.25) { self.view.layoutIfNeeded() }
    }

    private func load(reset: Bool) {
        guard !isLoading else { return }
        if reset {
            page = 1
            endReached = false
            seen.removeAll()
            comments = []
        }
        isLoading = true
        if comments.isEmpty { stateView.show(.loading) }

        let commentRequest: Single<ReplyDataDTO> = client.request(.comments(oid: resolvedOID, type: type, page: page))
        commentRequest
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] data in
                guard let self else { return }
                self.isLoading = false
                self.refreshController.endRefreshing()
                var replies = data.replies ?? []
                if self.page == 1, let top = data.upper?.top {
                    replies.insert(top, at: 0)
                }
                let items = replies.compactMap { reply -> CommentItem? in
                    let rpid = Int64(reply.rpid?.wrappedValue ?? 0)
                    guard rpid != 0, self.seen.insert(rpid).inserted else { return nil }
                    return CommentItem(
                        rpid: rpid,
                        name: reply.member?.uname ?? "未知用户",
                        avatarURL: VideoMapper.url(from: reply.member?.avatar),
                        message: reply.content?.message ?? "",
                        like: reply.like?.wrappedValue ?? 0,
                        ctime: reply.ctime?.wrappedValue ?? 0,
                        location: reply.replyControl?.location ?? ""
                    )
                }
                self.comments += items
                var snapshot = NSDiffableDataSourceSnapshot<Int, CommentItem>()
                snapshot.appendSections([0])
                snapshot.appendItems(self.comments, toSection: 0)
                self.dataSource.apply(snapshot, animatingDifferences: !reset)
                if self.comments.isEmpty {
                    self.stateView.show(.empty("还没有评论"))
                } else {
                    self.stateView.hide()
                }
                self.endReached = items.isEmpty
                if !items.isEmpty { self.page += 1 }
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.isLoading = false
                self.refreshController.endRefreshing()
                self.stateView.show(.error((error as? BiliError)?.errorDescription ?? "加载失败"))
            })
            .disposed(by: disposeBag)
    }
}

extension CommentsViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        sendComment()
        return true
    }
}

extension CommentsViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard !endReached, indexPath.row >= comments.count - 3 else { return }
        load(reset: false)
    }
}

final class CommentCell: UITableViewCell {
    static let reuseID = "CommentCell"

    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let metaLabel = UILabel()
    private let messageLabel = UILabel()
    private let likeLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = BiliColor.bgCard
        selectionStyle = .none

        avatarView.contentMode = .scaleAspectFill
        avatarView.clipsToBounds = true
        avatarView.layer.cornerRadius = 17
        avatarView.backgroundColor = BiliColor.skeleton

        nameLabel.font = BiliFont.body(13, weight: .semibold)
        nameLabel.textColor = BiliColor.textPrimary
        metaLabel.font = BiliFont.caption(10)
        metaLabel.textColor = BiliColor.textTertiary
        messageLabel.font = BiliFont.body(14)
        messageLabel.textColor = BiliColor.textPrimary
        messageLabel.numberOfLines = 0
        likeLabel.font = BiliFont.caption(11)
        likeLabel.textColor = BiliColor.textTertiary

        contentView.addSubviews(avatarView, nameLabel, metaLabel, messageLabel, likeLabel)
        avatarView.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(16)
            make.top.equalToSuperview().offset(12)
            make.width.height.equalTo(34)
        }
        nameLabel.snp.makeConstraints { make in
            make.leading.equalTo(avatarView.snp.trailing).offset(10)
            make.top.equalTo(avatarView)
            make.trailing.equalToSuperview().offset(-16)
        }
        metaLabel.snp.makeConstraints { make in
            make.leading.equalTo(nameLabel)
            make.top.equalTo(nameLabel.snp.bottom).offset(2)
            make.trailing.equalTo(nameLabel)
        }
        messageLabel.snp.makeConstraints { make in
            make.leading.equalTo(nameLabel)
            make.trailing.equalToSuperview().offset(-16)
            make.top.equalTo(metaLabel.snp.bottom).offset(6)
        }
        likeLabel.snp.makeConstraints { make in
            make.leading.equalTo(nameLabel)
            make.top.equalTo(messageLabel.snp.bottom).offset(8)
            make.bottom.equalToSuperview().offset(-12).priority(999)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with item: CommentItem) {
        avatarView.setBiliImage(url: item.avatarURL, targetSize: CGSize(width: 34, height: 34))
        nameLabel.text = item.name
        metaLabel.text = [item.location, item.ctime > 0 ? relativeTime(item.ctime) : nil].compactMap { $0 }.joined(separator: " · ")
        messageLabel.text = item.message
        likeLabel.text = "👍 \(item.like)"
        likeLabel.isHidden = item.like <= 0
    }

    private func relativeTime(_ timestamp: Int) -> String {
        let interval = Date().timeIntervalSince1970 - TimeInterval(timestamp)
        if interval < 3600 { return "\(max(1, Int(interval / 60))) 分钟前" }
        if interval < 86400 { return "\(Int(interval / 3600)) 小时前" }
        return "\(Int(interval / 86400)) 天前"
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        avatarView.kf.cancelDownloadTask()
        avatarView.image = nil
    }
}
