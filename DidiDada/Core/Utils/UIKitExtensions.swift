import UIKit
import Kingfisher
import SnapKit

extension UIView {
    func addSubviews(_ views: UIView...) {
        views.forEach { addSubview($0) }
    }

    func pinEdges(to view: UIView, insets: UIEdgeInsets = .zero) {
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: view.topAnchor, constant: insets.top),
            leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: insets.left),
            trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -insets.right),
            bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -insets.bottom)
        ])
    }
}

extension UIScrollView {
    func applyFloatingTabBarInset() {
        if #available(iOS 26.0, *) {
            contentInset.bottom = max(contentInset.bottom, 92)
            verticalScrollIndicatorInsets.bottom = max(verticalScrollIndicatorInsets.bottom, 92)
        }
    }
}

extension UIImageView {
    func setBiliImage(url: URL?, placeholder: UIImage? = nil, targetSize: CGSize? = nil) {
        let fallback = CGSize(width: 320, height: 180)
        let boundsSize = bounds.size
        let size = targetSize ?? ((boundsSize.width > 1 && boundsSize.height > 1) ? boundsSize : fallback)
        kf.setImage(
            with: url,
            placeholder: placeholder ?? UIImage(systemName: "photo"),
            options: [
                .processor(ResizingImageProcessor(referenceSize: size, mode: .aspectFill)),
                .scaleFactor(UIScreen.main.scale),
                .transition(.fade(0.15)),
                .requestModifier(AnyModifier { request in
                    var request = request
                    request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
                    request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
                    return request
                })
            ]
        )
    }
}

extension UIViewController {
    func showToast(_ message: String, duration: TimeInterval = 2.0) {
        guard let window = view.window ?? UIApplication.shared.windows.first else { return }
        let label = UILabel()
        label.text = message
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = BiliFont.body(14)
        label.textColor = .white
        label.backgroundColor = UIColor.black.withAlphaComponent(0.78)
        label.layer.cornerRadius = 10
        label.layer.masksToBounds = true
        label.alpha = 0
        window.addSubview(label)
        label.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.bottom.equalTo(window.safeAreaLayoutGuide.snp.bottom).offset(-60)
            make.leading.greaterThanOrEqualToSuperview().offset(32)
            make.trailing.lessThanOrEqualToSuperview().offset(-32)
        }
        label.layoutIfNeeded()
        UIView.animate(withDuration: 0.2) {
            label.alpha = 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            UIView.animate(withDuration: 0.2, animations: {
                label.alpha = 0
            }, completion: { _ in
                label.removeFromSuperview()
            })
        }
    }

    func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default))
        present(alert, animated: true)
    }
}

extension UIApplication {
    static var topViewController: UIViewController? {
        let keyWindow = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
        return topViewController(from: keyWindow?.rootViewController)
    }

    private static func topViewController(from root: UIViewController?) -> UIViewController? {
        if let navigation = root as? UINavigationController {
            return topViewController(from: navigation.visibleViewController)
        }
        if let tab = root as? UITabBarController {
            return topViewController(from: tab.selectedViewController)
        }
        if let presented = root?.presentedViewController {
            return topViewController(from: presented)
        }
        return root
    }
}
