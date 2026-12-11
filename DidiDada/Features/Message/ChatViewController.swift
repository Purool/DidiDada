import UIKit
import SnapKit
import RxSwift

final class ChatViewController: BaseViewController {
    private let talkerID: Int64
    private let name: String
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let inputBar = UIView()
    private let textField = UITextField()
    private let sendButton = UIButton(type: .system)

    private var messages: [ChatMessage] = []
    private var bottomConstraint: Constraint!
    private var timer: Timer?
    private var isLoading = false

    init(talkerID: Int64, name: String) {
        self.talkerID = talkerID
        self.name = name
        super.init(nibName: nil, bundle: nil)
        title = name
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setupUI() {
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        tableView.keyboardDismissMode = .interactive
        tableView.register(ChatMessageCell.self, forCellReuseIdentifier: ChatMessageCell.reuseID)

        inputBar.backgroundColor = BiliColor.bgCard
        textField.backgroundColor = BiliColor.bgElevated
        textField.textColor = BiliColor.textPrimary
        textField.font = BiliFont.body(14)
        textField.placeholder = "发消息…"
        textField.layer.cornerRadius = 18
        textField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        textField.leftViewMode = .always
        textField.delegate = self
        textField.returnKeyType = .send

        sendButton.setTitle("发送", for: .normal)
        sendButton.titleLabel?.font = BiliFont.body(14, weight: .semibold)
        sendButton.setTitleColor(BiliColor.brand, for: .normal)
        sendButton.addTarget(self, action: #selector(sendTapped), for: .touchUpInside)

        inputBar.addSubviews(textField, sendButton)
        view.addSubviews(tableView, inputBar)

        tableView.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(inputBar.snp.top)
        }
        inputBar.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.height.equalTo(56)
            bottomConstraint = make.bottom.equalTo(view.safeAreaLayoutGuide.snp.bottom).constraint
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

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChange(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide), name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    override func bindViewModel() {
        loadMessages()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { [weak self] _ in
            self?.loadMessages()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        timer?.invalidate()
    }

    private func loadMessages() {
        guard !isLoading else { return }
        isLoading = true
        AppContext.shared.messageService.messages(talkerID: talkerID)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] messages in
                guard let self else { return }
                self.isLoading = false
                let changed = messages != self.messages
                self.messages = messages
                if changed {
                    self.tableView.reloadData()
                    self.scrollToBottom()
                }
                self.updateEmptyState()
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.isLoading = false
                if self.messages.isEmpty {
                    self.showError(error)
                }
            })
            .disposed(by: disposeBag)
    }

    private func updateEmptyState() {
        if messages.isEmpty {
            let label = UILabel()
            label.text = "还没有消息，打个招呼吧"
            label.font = BiliFont.body(14)
            label.textColor = BiliColor.textTertiary
            label.textAlignment = .center
            tableView.backgroundView = label
        } else {
            tableView.backgroundView = nil
        }
    }

    private func scrollToBottom() {
        guard !messages.isEmpty else { return }
        tableView.scrollToRow(at: IndexPath(row: messages.count - 1, section: 0), at: .bottom, animated: false)
    }

    @objc private func sendTapped() {
        guard let text = textField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return }
        sendButton.isEnabled = false
        AppContext.shared.messageService.send(talkerID: talkerID, text: text)
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] in
                guard let self else { return }
                self.sendButton.isEnabled = true
                self.textField.text = nil
                self.loadMessages()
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
}

extension ChatViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        messages.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: ChatMessageCell.reuseID, for: indexPath) as! ChatMessageCell
        cell.configure(with: messages[indexPath.row])
        return cell
    }
}

extension ChatViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        sendTapped()
        return true
    }
}

final class ChatMessageCell: UITableViewCell {
    static let reuseID = "ChatMessageCell"

    private let bubble = UIView()
    private let label = UILabel()
    private var bubbleLeading: Constraint!
    private var bubbleTrailing: Constraint!

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none

        bubble.layer.cornerRadius = 12
        bubble.layer.masksToBounds = true
        label.font = BiliFont.body(14)
        label.numberOfLines = 0

        bubble.addSubview(label)
        contentView.addSubview(bubble)
        label.snp.makeConstraints { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12))
        }
        bubble.snp.makeConstraints { make in
            make.top.equalToSuperview().offset(4)
            make.bottom.equalToSuperview().offset(-4)
            make.width.lessThanOrEqualToSuperview().multipliedBy(0.72)
        }
        bubbleLeading = bubble.snp.prepareConstraints { make in
            make.leading.equalToSuperview().offset(16)
        }.first
        bubbleTrailing = bubble.snp.prepareConstraints { make in
            make.trailing.equalToSuperview().offset(-16)
        }.first
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with message: ChatMessage) {
        label.text = message.text
        bubbleLeading.isActive = !message.isMine
        bubbleTrailing.isActive = message.isMine
        bubble.backgroundColor = message.isMine ? BiliColor.brand : BiliColor.bgElevated
        label.textColor = message.isMine ? .white : BiliColor.textPrimary
    }
}
