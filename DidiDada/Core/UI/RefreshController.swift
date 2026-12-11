import UIKit
#if canImport(KafkaRefresh)
import KafkaRefresh
#endif

final class RefreshController {
    var onRefresh: (() -> Void)?

    private weak var scrollView: UIScrollView?
    private let fallbackControl = UIRefreshControl()

    func attach(to scrollView: UIScrollView) {
        self.scrollView = scrollView
        #if canImport(KafkaRefresh)
        scrollView.bindHeadRefreshHandler(
            { [weak self] in self?.onRefresh?() },
            themeColor: BiliColor.brand,
            refreshStyle: .animatableArrow
        )
        #else
        fallbackControl.tintColor = BiliColor.brand
        fallbackControl.addTarget(self, action: #selector(refreshChanged), for: .valueChanged)
        scrollView.refreshControl = fallbackControl
        #endif
    }

    func beginRefreshing() {
        #if canImport(KafkaRefresh)
        scrollView?.headRefreshControl?.beginRefreshing()
        #else
        fallbackControl.beginRefreshing()
        #endif
    }

    func endRefreshing() {
        #if canImport(KafkaRefresh)
        scrollView?.headRefreshControl?.endRefreshing()
        #else
        fallbackControl.endRefreshing()
        #endif
    }

    #if !canImport(KafkaRefresh)
    @objc private func refreshChanged() {
        onRefresh?()
    }
    #endif
}
