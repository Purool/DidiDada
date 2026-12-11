import UIKit
import SnapKit
import RxSwift
import RxCocoa
import SwifterSwift

private enum SearchDisplayItem: Hashable {
    case video(VideoItem)
    case user(UserItem)
    case bangumi(BangumiSummary)
    case article(ArticleSummary)
    case hotWord(String)
    case history(String)
}

final class SearchViewController: BaseViewController {
    private let initialScope: SearchType?
    private let viewModel = SearchViewModel()
    private let searchRelay = PublishRelay<String>()
    private let loadMoreRelay = PublishRelay<Void>()
    private let scopeRelay = PublishRelay<SearchType>()

    private let searchBar = UISearchBar()
    private let segmented = UISegmentedControl(items: SearchType.allCases.map { $0.title })
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stateView = StateView()
    private var dataSource: UITableViewDiffableDataSource<Int, SearchDisplayItem>!
    private var hotWords: [String] = []
    private var history: [String] = []
    private var currentResults: [SearchDisplayItem] = []
    private var isSearching = false

    init(initialScope: SearchType? = nil) {
        self.initialScope = initialScope
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setupUI() {
        title = "搜索"
        navigationItem.largeTitleDisplayMode = .never
        searchBar.placeholder = "搜索视频、UP 主、番剧、专栏"
        searchBar.searchBarStyle = .minimal
        searchBar.delegate = self
        searchBar.searchTextField.backgroundColor = BiliColor.bgCard
        searchBar.searchTextField.textColor = BiliColor.textPrimary

        segmented.selectedSegmentIndex = initialScope.flatMap { SearchType.allCases.firstIndex(of: $0) } ?? 0
        segmented.selectedSegmentTintColor = BiliColor.brand
        segmented.addTarget(self, action: #selector(scopeChanged), for: .valueChanged)

        tableView.backgroundColor = BiliColor.bgBase
        tableView.separatorColor = BiliColor.separator
        tableView.keyboardDismissMode = .onDrag
        tableView.delegate = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 95
        tableView.applyFloatingTabBarInset()
        tableView.register(VideoRowCell.self, forCellReuseIdentifier: VideoRowCell.reuseID)
        tableView.register(UserCell.self, forCellReuseIdentifier: UserCell.reuseID)
        tableView.register(SearchResultCell.self, forCellReuseIdentifier: SearchResultCell.reuseID)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "TextCell")

        let stack = UIStackView(arrangedSubviews: [searchBar, segmented])
        stack.axis = .vertical
        stack.spacing = 4
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 4, left: 12, bottom: 6, right: 12)

        view.addSubviews(stack, tableView, stateView)
        stack.snp.makeConstraints { make in
            make.top.equalTo(view.safeAreaLayoutGuide)
            make.leading.trailing.equalToSuperview()
        }
        tableView.snp.makeConstraints { make in
            make.top.equalTo(stack.snp.bottom)
            make.leading.trailing.bottom.equalToSuperview()
        }
        stateView.snp.makeConstraints { make in
            make.top.equalTo(stack.snp.bottom)
            make.leading.trailing.bottom.equalToSuperview()
        }
        stateView.onRetry = { [weak self] in
            guard let self, let keyword = self.searchBar.text, !keyword.isEmpty else { return }
            self.searchRelay.accept(keyword)
        }

        dataSource = UITableViewDiffableDataSource<Int, SearchDisplayItem>(tableView: tableView) { tableView, indexPath, item in
            switch item {
            case .video(let video):
                let cell = tableView.dequeueReusableCell(withIdentifier: VideoRowCell.reuseID, for: indexPath) as! VideoRowCell
                cell.configure(with: video)
                return cell
            case .user(let user):
                let cell = tableView.dequeueReusableCell(withIdentifier: UserCell.reuseID, for: indexPath) as! UserCell
                cell.configure(with: user)
                return cell
            case .bangumi(let bangumi):
                let cell = tableView.dequeueReusableCell(withIdentifier: SearchResultCell.reuseID, for: indexPath) as! SearchResultCell
                cell.configure(
                    title: bangumi.title,
                    coverURL: bangumi.coverURL,
                    meta: [bangumi.style, bangumi.area, bangumi.score > 0 ? String(format: "%.1f 分", bangumi.score) : nil].compactMap { $0 }.joined(separator: " · ")
                )
                return cell
            case .article(let article):
                let cell = tableView.dequeueReusableCell(withIdentifier: SearchResultCell.reuseID, for: indexPath) as! SearchResultCell
                cell.configure(
                    title: article.title,
                    coverURL: article.coverURL,
                    meta: "\(article.category) · \(article.viewCount.compactText) 阅读"
                )
                return cell
            case .hotWord(let word), .history(let word):
                let cell = tableView.dequeueReusableCell(withIdentifier: "TextCell", for: indexPath)
                cell.backgroundColor = BiliColor.bgCard
                cell.textLabel?.text = word
                cell.textLabel?.font = BiliFont.body(14)
                cell.textLabel?.textColor = BiliColor.textPrimary
                return cell
            }
        }
    }

    override func bindViewModel() {
        let output = viewModel.transform(input: .init(search: searchRelay, loadMore: loadMoreRelay, scope: scopeRelay))

        output.results
            .drive(onNext: { [weak self] results in
                self?.applyResults(results)
            })
            .disposed(by: disposeBag)

        output.hotWords
            .drive(onNext: { [weak self] words in
                guard let self else { return }
                self.hotWords = words
                if !self.isSearching { self.showDiscovery() }
            })
            .disposed(by: disposeBag)

        output.isLoading
            .drive(onNext: { [weak self] isLoading in
                guard let self else { return }
                if isLoading {
                    self.stateView.show(.loading)
                } else if !self.currentResults.isEmpty {
                    self.stateView.hide()
                }
            })
            .disposed(by: disposeBag)

        output.error
            .drive(onNext: { [weak self] error in
                guard let self else { return }
                self.stateView.show(.error(error.errorDescription ?? "搜索失败"))
            })
            .disposed(by: disposeBag)

        if let initialScope {
            scopeRelay.accept(initialScope)
        }
        loadHistory()
        viewModel.loadHotWords()
        showDiscovery()
    }

    private func loadHistory() {
        history = UserDefaults.standard.stringArray(forKey: "SearchHistory") ?? []
    }

    private func saveHistory(_ keyword: String) {
        let value = keyword.trimmed
        guard !value.isEmpty else { return }
        history.removeAll { $0 == value }
        history.insert(value, at: 0)
        history = Array(history.prefix(20))
        UserDefaults.standard.set(history, forKey: "SearchHistory")
    }

    private func showDiscovery() {
        isSearching = false
        currentResults = []
        var snapshot = NSDiffableDataSourceSnapshot<Int, SearchDisplayItem>()
        if !hotWords.isEmpty {
            snapshot.appendSections([0])
            snapshot.appendItems(hotWords.map { .hotWord($0) }, toSection: 0)
        }
        if !history.isEmpty {
            let section = hotWords.isEmpty ? 0 : 1
            snapshot.appendSections([section])
            snapshot.appendItems(history.map { .history($0) }, toSection: section)
        }
        dataSource.apply(snapshot, animatingDifferences: false)
        stateView.hide()
    }

    private func applyResults(_ results: [SearchResultItem]) {
        isSearching = true
        currentResults = results.map { item -> SearchDisplayItem in
            switch item {
            case .video(let video): return .video(video)
            case .user(let user): return .user(user)
            case .bangumi(let bangumi): return .bangumi(bangumi)
            case .article(let article): return .article(article)
            }
        }
        var snapshot = NSDiffableDataSourceSnapshot<Int, SearchDisplayItem>()
        snapshot.appendSections([0])
        snapshot.appendItems(currentResults, toSection: 0)
        dataSource.apply(snapshot, animatingDifferences: true)
        if currentResults.isEmpty {
            stateView.show(.empty("没有找到相关内容"))
        } else {
            stateView.hide()
        }
    }

    @objc private func scopeChanged() {
        guard SearchType.allCases.indices.contains(segmented.selectedSegmentIndex) else { return }
        scopeRelay.accept(SearchType.allCases[segmented.selectedSegmentIndex])
    }

    private func submitSearch() {
        guard let keyword = searchBar.text?.trimmed, !keyword.isEmpty else { return }
        saveHistory(keyword)
        isSearching = true
        currentResults = []
        stateView.show(.loading)
        searchRelay.accept(keyword)
        searchBar.resignFirstResponder()
    }
}

extension SearchViewController: UISearchBarDelegate {
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        submitSearch()
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        if searchText.trimmed.isEmpty {
            showDiscovery()
            loadHistory()
        }
    }
}

extension SearchViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard !isSearching else { return nil }
        let label = UILabel()
        label.text = hotWords.isEmpty ? "搜索历史" : (section == 0 ? "热搜" : "搜索历史")
        label.font = BiliFont.body(13, weight: .semibold)
        label.textColor = BiliColor.textSecondary
        let container = UIView()
        container.backgroundColor = BiliColor.bgBase
        container.addSubview(label)
        label.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(16)
            make.bottom.equalToSuperview().offset(-4)
        }
        return container
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        isSearching ? 0 : 28
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        guard let item = dataSource.itemIdentifier(for: indexPath) else { return 95 }
        switch item {
        case .video, .bangumi, .article: return 95
        case .user: return 78
        case .hotWord, .history: return 48
        }
    }

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard isSearching, indexPath.row >= currentResults.count - 3 else { return }
        loadMoreRelay.accept(())
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let item = dataSource.itemIdentifier(for: indexPath) else { return }
        switch item {
        case .video(let video):
            AppRouter.shared.push(.video(bvid: video.bvid))
        case .user(let user):
            AppRouter.shared.push(.user(mid: user.mid))
        case .bangumi(let bangumi):
            AppRouter.shared.push(.bangumi(seasonID: bangumi.seasonID))
        case .article(let article):
            AppRouter.shared.push(.article(cvid: article.cvid))
        case .hotWord(let word), .history(let word):
            searchBar.text = word
            submitSearch()
        }
    }
}


final class SearchResultCell: UITableViewCell {
    static let reuseID = "SearchResultCell"

    private let coverView = UIImageView()
    private let titleLabel = UILabel()
    private let metaLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = BiliColor.bgCard
        selectionStyle = .none

        coverView.contentMode = .scaleAspectFill
        coverView.clipsToBounds = true
        coverView.layer.cornerRadius = 6
        coverView.backgroundColor = BiliColor.skeleton

        titleLabel.font = BiliFont.body(14, weight: .medium)
        titleLabel.textColor = BiliColor.textPrimary
        titleLabel.numberOfLines = 2

        metaLabel.font = BiliFont.caption(11)
        metaLabel.textColor = BiliColor.textTertiary
        metaLabel.numberOfLines = 1

        contentView.addSubviews(coverView, titleLabel, metaLabel)
        coverView.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(16)
            make.centerY.equalToSuperview()
            make.width.equalTo(126)
            make.height.equalTo(71)
        }
        titleLabel.snp.makeConstraints { make in
            make.leading.equalTo(coverView.snp.trailing).offset(10)
            make.trailing.equalToSuperview().offset(-16)
            make.top.equalTo(coverView).offset(2)
        }
        metaLabel.snp.makeConstraints { make in
            make.leading.equalTo(titleLabel)
            make.trailing.equalTo(titleLabel)
            make.top.equalTo(titleLabel.snp.bottom).offset(6)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(title: String, coverURL: URL?, meta: String) {
        titleLabel.text = title
        metaLabel.text = meta
        coverView.setBiliImage(url: coverURL, targetSize: CGSize(width: 130, height: 73))
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        coverView.kf.cancelDownloadTask()
        coverView.image = nil
    }
}
