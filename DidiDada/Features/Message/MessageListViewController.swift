import UIKit
import SnapKit
import RxSwift

final class MessageListViewController: BaseViewController {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stateView = StateView()
    private let refreshController = RefreshController()
    private var sessions: [MessageSession] = []
    private var enriching: Set<Int64> = []

    override func setupUI() {
        title = "私信"
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.rowHeight = 74
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(MessageSessionCell.self, forCellReuseIdentifier: MessageSessionCell.reuseID)
        view.addSubviews(tableView, stateView)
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
        guard AppContext.shared.cookieStore.isLoggedIn else {
            stateView.show(.error("请先登录"))
            return
        }
        if sessions.isEmpty { stateView.show(.loading) }
        AppContext.shared.messageService.sessions()
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] sessions in
                guard let self else { return }
                self.refreshController.endRefreshing()
                self.sessions = sessions
                self.tableView.reloadData()
                if sessions.isEmpty {
                    self.stateView.show(.empty("暂无会话"))
                } else {
                    self.stateView.hide()
                }
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.refreshController.endRefreshing()
                self.stateView.show(.error((error as? BiliError)?.errorDescription ?? "私信加载失败"))
            })
            .disposed(by: disposeBag)
    }

    private func enrichIfNeeded(at index: Int) {
        guard sessions.indices.contains(index) else { return }
        let session = sessions[index]
        guard !session.isSystem, session.name.hasPrefix("用户 "), !enriching.contains(session.talkerID) else { return }
        enriching.insert(session.talkerID)
        AppContext.shared.messageService.userCard(mid: session.talkerID)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] name, avatar in
                guard let self else { return }
                self.enriching.remove(session.talkerID)
                guard let currentIndex = self.sessions.firstIndex(where: { $0.talkerID == session.talkerID }) else { return }
                self.sessions[currentIndex].name = name
                self.sessions[currentIndex].avatarURL = avatar
                self.tableView.reloadRows(at: [IndexPath(row: currentIndex, section: 0)], with: .none)
            }, onFailure: { [weak self] _ in
                self?.enriching.remove(session.talkerID)
            })
            .disposed(by: disposeBag)
    }
}

extension MessageListViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sessions.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: MessageSessionCell.reuseID, for: indexPath) as! MessageSessionCell
        cell.configure(with: sessions[indexPath.row])
        enrichIfNeeded(at: indexPath.row)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let session = sessions[indexPath.row]
        let chat = ChatViewController(talkerID: session.talkerID, name: session.name)
        chat.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(chat, animated: true)
    }
}

final class MessageSessionCell: UITableViewCell {
    static let reuseID = "MessageSessionCell"

    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let lastLabel = UILabel()
    private let timeLabel = UILabel()
    private let unreadLabel = UILabel()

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

        lastLabel.font = BiliFont.caption(12)
        lastLabel.textColor = BiliColor.textTertiary
        lastLabel.numberOfLines = 1

        timeLabel.font = BiliFont.caption(10)
        timeLabel.textColor = BiliColor.textTertiary
        timeLabel.textAlignment = .right

        unreadLabel.font = BiliFont.number(10, weight: .bold)
        unreadLabel.textColor = .white
        unreadLabel.backgroundColor = BiliColor.brand
        unreadLabel.textAlignment = .center
        unreadLabel.layer.cornerRadius = 8
        unreadLabel.layer.masksToBounds = true
        unreadLabel.isHidden = true

        contentView.addSubviews(avatarView, nameLabel, lastLabel, timeLabel, unreadLabel)
        avatarView.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(16)
            make.centerY.equalToSuperview()
            make.width.height.equalTo(48)
        }
        nameLabel.snp.makeConstraints { make in
            make.leading.equalTo(avatarView.snp.trailing).offset(12)
            make.top.equalToSuperview().offset(12)
            make.trailing.lessThanOrEqualTo(timeLabel.snp.leading).offset(-8)
        }
        lastLabel.snp.makeConstraints { make in
            make.leading.equalTo(nameLabel)
            make.top.equalTo(nameLabel.snp.bottom).offset(4)
            make.trailing.equalToSuperview().offset(-16)
        }
        timeLabel.snp.makeConstraints { make in
            make.trailing.equalToSuperview().offset(-16)
            make.top.equalToSuperview().offset(14)
            make.width.equalTo(72)
        }
        unreadLabel.snp.makeConstraints { make in
            make.trailing.equalToSuperview().offset(-16)
            make.bottom.equalToSuperview().offset(-14)
            make.width.greaterThanOrEqualTo(16)
            make.height.equalTo(16)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with session: MessageSession) {
        avatarView.setBiliImage(url: session.avatarURL, placeholder: UIImage(systemName: "person.crop.circle.fill"), targetSize: CGSize(width: 48, height: 48))
        nameLabel.text = session.name
        lastLabel.text = session.lastText
        timeLabel.text = session.timestamp > 0 ? VideoMapper.relativeTime(session.timestamp) : ""
        unreadLabel.isHidden = session.unreadCount <= 0
        unreadLabel.text = session.unreadCount > 99 ? "99+" : "\(session.unreadCount)"
    }
}
