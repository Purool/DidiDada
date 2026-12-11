import UIKit
import WebKit
import SnapKit

final class ArticleViewController: BaseViewController {
    private let cvid: Int64
    private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())

    init(cvid: Int64) {
        self.cvid = cvid
        super.init(nibName: nil, bundle: nil)
        title = "专栏"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setupUI() {
        webView.allowsBackForwardNavigationGestures = true
        view.addSubview(webView)
        webView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        guard let url = URL(string: "https://www.bilibili.com/read/cv\(cvid)") else { return }
        webView.load(URLRequest(url: url))
    }
}
