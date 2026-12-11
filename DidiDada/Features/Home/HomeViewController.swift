import UIKit
import SnapKit
import RxSwift
import RxCocoa
import Kingfisher

final class HomeViewController: BaseViewController {
    private let viewModel = HomeViewModel()
    private let refreshRelay = PublishRelay<Void>()
    private let loadMoreRelay = PublishRelay<Void>()
    private let stateView = StateView()
    private let refreshController = RefreshController()
    private var dataSource: UICollectionViewDiffableDataSource<Int, VideoItem>!
    private var collectionView: UICollectionView!
    private var items: [VideoItem] = []

    override func setupUI() {
        title = "推荐"
        navigationItem.largeTitleDisplayMode = .never
        setupAvatarButton()

        let configuration = UICollectionViewCompositionalLayoutConfiguration()
        configuration.interSectionSpacing = 0
        let layout = UICollectionViewCompositionalLayout(section: makeSection(), configuration: configuration)
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = BiliColor.bgBase
        collectionView.alwaysBounceVertical = true
        collectionView.delegate = self
        collectionView.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 16, right: 0)
        collectionView.applyFloatingTabBarInset()
        collectionView.register(VideoCardCell.self, forCellWithReuseIdentifier: VideoCardCell.reuseID)
        view.addSubview(collectionView)
        collectionView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        let registration = UICollectionView.CellRegistration<VideoCardCell, VideoItem> { cell, _, item in
            cell.configure(with: item)
        }
        dataSource = UICollectionViewDiffableDataSource<Int, VideoItem>(collectionView: collectionView) { collectionView, indexPath, item in
            collectionView.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: item)
        }

        view.addSubview(stateView)
        stateView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        stateView.onRetry = { [weak self] in
            self?.refreshRelay.accept(())
        }

        refreshController.attach(to: collectionView)
        refreshController.onRefresh = { [weak self] in
            self?.refreshRelay.accept(())
        }
    }

    override func bindViewModel() {
        let output = viewModel.transform(input: .init(refresh: refreshRelay, loadMore: loadMoreRelay))

        output.items
            .drive(onNext: { [weak self] items in
                self?.apply(items)
            })
            .disposed(by: disposeBag)

        output.isLoading
            .drive(onNext: { [weak self] isLoading in
                guard let self else { return }
                if isLoading {
                    if self.items.isEmpty { self.stateView.show(.loading) }
                } else {
                    self.refreshController.endRefreshing()
                    if self.items.isEmpty {
                        self.stateView.show(.empty("暂时没有推荐内容，下拉试试"))
                    } else {
                        self.stateView.hide()
                    }
                }
            })
            .disposed(by: disposeBag)

        output.error
            .drive(onNext: { [weak self] error in
                guard let self else { return }
                self.refreshController.endRefreshing()
                if self.items.isEmpty {
                    self.stateView.show(.error(error.errorDescription ?? "加载失败"))
                } else {
                    self.showError(error)
                }
            })
            .disposed(by: disposeBag)

        refreshRelay.accept(())
    }

    private func makeSection() -> NSCollectionLayoutSection {
        let item = NSCollectionLayoutItem(layoutSize: .init(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(220)
        ))
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: .init(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(220)
        ), subitem: item, count: 2)
        group.interItemSpacing = .fixed(8)
        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 8
        section.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 12, trailing: 12)
        return section
    }

    private func apply(_ items: [VideoItem]) {
        self.items = items
        var snapshot = NSDiffableDataSourceSnapshot<Int, VideoItem>()
        snapshot.appendSections([0])
        snapshot.appendItems(items, toSection: 0)
        dataSource.apply(snapshot, animatingDifferences: true)
        if !items.isEmpty {
            stateView.hide()
        }
    }

    private func setupAvatarButton() {
        guard AppContext.shared.cookieStore.isLoggedIn else {
            navigationItem.rightBarButtonItem = UIBarButtonItem(
                image: UIImage(systemName: "person.crop.circle"),
                style: .plain,
                target: self,
                action: #selector(openProfile)
            )
            return
        }
        let imageView = UIImageView(frame: CGRect(x: 0, y: 0, width: 32, height: 32))
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 16
        imageView.backgroundColor = BiliColor.skeleton
        imageView.isUserInteractionEnabled = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.widthAnchor.constraint(equalToConstant: 32).isActive = true
        imageView.heightAnchor.constraint(equalToConstant: 32).isActive = true
        imageView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(openProfile)))
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: imageView)

        let navRequest: Single<NavDataDTO> = AppContext.shared.client.request(.nav)
        navRequest
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { data in
                imageView.setBiliImage(url: VideoMapper.url(from: data.face))
            })
            .disposed(by: disposeBag)
    }

    @objc private func openProfile() {
        tabBarController?.selectedIndex = 4
    }
}

extension HomeViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        guard indexPath.item >= items.count - 4 else { return }
        loadMoreRelay.accept(())
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard items.indices.contains(indexPath.item) else { return }
        AppRouter.shared.push(.video(bvid: items[indexPath.item].bvid))
    }
}
