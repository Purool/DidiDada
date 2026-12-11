import UIKit
import SnapKit

final class StateView: UIView {
    enum State {
        case loading
        case empty(String)
        case error(String)
    }

    var onRetry: (() -> Void)?

    private let spinner = UIActivityIndicatorView(style: .medium)
    private let messageLabel = UILabel()
    private let retryButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = BiliColor.bgBase
        isHidden = true

        messageLabel.font = BiliFont.body(14)
        messageLabel.textColor = BiliColor.textSecondary
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        retryButton.setTitle("重试", for: .normal)
        retryButton.titleLabel?.font = BiliFont.body(14, weight: .semibold)
        retryButton.setTitleColor(BiliColor.brand, for: .normal)
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.isHidden = true

        let stack = UIStackView(arrangedSubviews: [spinner, messageLabel, retryButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.leading.greaterThanOrEqualToSuperview().offset(32)
            make.trailing.lessThanOrEqualToSuperview().offset(-32)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ state: State, actionTitle: String? = nil) {
        isHidden = false
        retryButton.isHidden = true
        if let actionTitle {
            retryButton.setTitle(actionTitle, for: .normal)
        } else {
            retryButton.setTitle("重试", for: .normal)
        }
        switch state {
        case .loading:
            spinner.startAnimating()
            messageLabel.text = "加载中…"
        case .empty(let message):
            spinner.stopAnimating()
            messageLabel.text = message
            retryButton.isHidden = actionTitle == nil
        case .error(let message):
            spinner.stopAnimating()
            messageLabel.text = message
            retryButton.isHidden = false
        }
    }

    func hide() {
        spinner.stopAnimating()
        isHidden = true
    }

    @objc private func retryTapped() {
        onRetry?()
    }
}
