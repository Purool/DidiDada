import UIKit
import SnapKit
import Kingfisher

final class SettingsViewController: BaseViewController {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let appearanceModes = AppearanceMode.allCases

    override func setupUI() {
        title = "设置"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "SettingsCell")
        view.addSubview(tableView)
        tableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    private var isLoggedIn: Bool { AppContext.shared.cookieStore.isLoggedIn }
}

extension SettingsViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        isLoggedIn ? 4 : 3
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return appearanceModes.count
        case 1: return 2
        case 2: return 2
        default: return 1
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "外观"
        case 1: return "缓存"
        case 2: return "关于"
        default: return "账号"
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsCell", for: indexPath)
        cell.backgroundColor = BiliColor.bgCard
        cell.textLabel?.font = BiliFont.body(15)
        cell.textLabel?.textColor = BiliColor.textPrimary
        cell.accessoryType = .none
        switch indexPath.section {
        case 0:
            let mode = appearanceModes[indexPath.row]
            cell.textLabel?.text = mode.title
            cell.accessoryType = ThemeManager.shared.mode == mode ? .checkmark : .none
        case 1:
            cell.textLabel?.text = indexPath.row == 0 ? "清理图片缓存" : "清理网络缓存"
        case 2:
            if indexPath.row == 0 {
                cell.textLabel?.text = "关于滴滴哒哒"
            } else {
                cell.textLabel?.text = "开源协议（GPLv3）"
            }
        default:
            cell.textLabel?.text = "退出登录"
            cell.textLabel?.textColor = BiliColor.danger
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch indexPath.section {
        case 0:
            ThemeManager.shared.setMode(appearanceModes[indexPath.row])
            tableView.reloadData()
        case 1:
            if indexPath.row == 0 {
                clearImageCache()
            } else {
                URLCache.shared.removeAllCachedResponses()
                showToast("网络缓存已清理")
            }
        case 2:
            if indexPath.row == 0 {
                let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
                showAlert(
                    title: "滴滴哒哒 \(version)",
                    message: "一个使用 UIKit 重写的第三方 B 站客户端。\n非官方产品，与哔哩哔哩无合作关系。"
                )
            } else {
                showAlert(title: "开源协议", message: "本项目遵循 GNU General Public License v3.0。\n源码与许可证见仓库根目录 LICENSE。")
            }
        default:
            logout()
        }
    }

    private func clearImageCache() {
        KingfisherManager.shared.cache.clearMemoryCache()
        KingfisherManager.shared.cache.clearDiskCache {
            DispatchQueue.main.async {
                self.showToast("图片缓存已清理")
            }
        }
    }

    private func logout() {
        let alert = UIAlertController(title: "退出登录", message: "确定要退出当前账号吗？", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "退出", style: .destructive, handler: { _ in
            AppContext.shared.cookieStore.clear()
            NotificationCenter.default.post(name: .accountDidChange, object: nil)
            self.tableView.reloadData()
            self.showToast("已退出登录")
        }))
        present(alert, animated: true)
    }
}
