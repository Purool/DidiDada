import UIKit
import SnapKit
import RxSwift
import CoreImage

final class LoginViewController: BaseViewController {
    private let qrImageView = UIImageView()
    private let statusLabel = UILabel()
    private let refreshButton = UIButton(type: .system)
    private var pollingDisposable: Disposable?
    private var qrKey: String?

    override func setupUI() {
        title = "登录"
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "关闭",
            style: .plain,
            target: self,
            action: #selector(closeTapped)
        )

        let tipLabel = UILabel()
        tipLabel.text = "使用哔哩哔哩客户端扫码登录"
        tipLabel.font = BiliFont.body(14)
        tipLabel.textColor = BiliColor.textSecondary
        tipLabel.textAlignment = .center

        qrImageView.contentMode = .scaleAspectFit
        qrImageView.backgroundColor = .white
        qrImageView.layer.cornerRadius = 12
        qrImageView.layer.masksToBounds = true

        statusLabel.text = "正在生成二维码…"
        statusLabel.font = BiliFont.body(13)
        statusLabel.textColor = BiliColor.textSecondary
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0

        refreshButton.setTitle("刷新二维码", for: .normal)
        refreshButton.setTitleColor(BiliColor.brand, for: .normal)
        refreshButton.titleLabel?.font = BiliFont.body(14, weight: .semibold)
        refreshButton.addTarget(self, action: #selector(reloadQR), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [tipLabel, qrImageView, statusLabel, refreshButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        view.addSubview(stack)
        stack.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.leading.greaterThanOrEqualToSuperview().offset(32)
            make.trailing.lessThanOrEqualToSuperview().offset(-32)
        }
        qrImageView.snp.makeConstraints { make in
            make.width.height.equalTo(220)
        }
        refreshButton.snp.makeConstraints { make in
            make.height.equalTo(36)
        }
    }

    override func bindViewModel() {
        loadQRCode()
    }

    private func loadQRCode() {
        pollingDisposable?.dispose()
        statusLabel.text = "正在生成二维码…"
        refreshButton.isEnabled = false
        AppContext.shared.loginService.generate()
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] code in
                guard let self else { return }
                self.qrKey = code.key
                self.qrImageView.image = self.makeQRImage(code.url.absoluteString)
                self.statusLabel.text = "等待扫码…"
                self.refreshButton.isEnabled = true
                self.startPolling(key: code.key)
            }, onFailure: { [weak self] error in
                guard let self else { return }
                self.statusLabel.text = (error as? BiliError)?.errorDescription ?? "二维码生成失败"
                self.refreshButton.isEnabled = true
            })
            .disposed(by: disposeBag)
    }

    private func startPolling(key: String) {
        pollingDisposable = Observable<Int>
            .interval(.seconds(2), scheduler: MainScheduler.instance)
            .flatMapLatest { [weak self] _ -> Observable<QRLoginStatus> in
                guard let self else { return .empty() }
                return AppContext.shared.loginService.poll(key: key).asObservable()
            }
            .subscribe(onNext: { [weak self] status in
                guard let self else { return }
                switch status {
                case .waiting:
                    self.statusLabel.text = "等待扫码…"
                case .scanned:
                    self.statusLabel.text = "已扫码，请在手机上确认"
                case .expired:
                    self.statusLabel.text = "二维码已过期，请刷新"
                    self.pollingDisposable?.dispose()
                case .success:
                    if AppContext.shared.cookieStore.isLoggedIn {
                        self.statusLabel.text = "登录成功"
                        self.pollingDisposable?.dispose()
                        NotificationCenter.default.post(name: .accountDidChange, object: nil)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            self.dismiss(animated: true)
                        }
                    } else {
                        self.statusLabel.text = "登录成功但未获取到凭据，请刷新二维码重试"
                    }
                case .failure(let message):
                    self.statusLabel.text = message
                }
            }, onError: { [weak self] error in
                self?.statusLabel.text = (error as? BiliError)?.errorDescription ?? "登录轮询失败"
            })
    }

    private func makeQRImage(_ string: String) -> UIImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(string.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        let context = CIContext()
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    @objc private func reloadQR() {
        loadQRCode()
    }

    @objc private func closeTapped() {
        pollingDisposable?.dispose()
        dismiss(animated: true)
    }

    deinit {
        pollingDisposable?.dispose()
    }
}
