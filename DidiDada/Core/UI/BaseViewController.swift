import UIKit
import RxSwift

class BaseViewController: UIViewController {
    let disposeBag = DisposeBag()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BiliColor.bgBase
        navigationItem.backButtonDisplayMode = .minimal
        setupUI()
        bindViewModel()
    }

    func setupUI() {}
    func bindViewModel() {}

    override var preferredStatusBarStyle: UIStatusBarStyle {
        traitCollection.userInterfaceStyle == .dark ? .lightContent : .default
    }

    func showError(_ error: Error) {
        if let biliError = error as? BiliError {
            showToast(biliError.errorDescription ?? "请求失败")
        } else {
            showToast(error.localizedDescription)
        }
    }
}
