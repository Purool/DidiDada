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
    private var profileBarButton: UIBarButtonItem?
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
        let button = UIBarButtonItem(
            image: UIImage(systemName: "person.crop.circle"),
            style: .plain,
            target: self,
            action: #selector(openProfile)
        )
        profileBarButton = button
        navigationItem.rightBarButtonItem = button

        guard AppContext.shared.cookieStore.isLoggedIn else { return }

        let navRequest: Single<NavDataDTO> = AppContext.shared.client.request(.nav)
        navRequest
            .observe(on: MainScheduler.instance)
            .subscribe(onSuccess: { [weak self] data in
                guard let self, let url = VideoMapper.url(from: data.face) else { return }
                let options: KingfisherOptionsInfo = [
                    .requestModifier(AnyModifier { request in
                        var request = request
                        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
                        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
                        return request
                    })
                ]
                KingfisherManager.shared.retrieveImage(with: url, options: options) { [weak self] result in
                    guard let self, case .success(let value) = result else { return }
                    let avatar = self.roundedAvatar(value.image, size: CGSize(width: 28, height: 28))
                    self.profileBarButton?.image = avatar.withRenderingMode(.alwaysOriginal)
                }
            })
            .disposed(by: disposeBag)
    }

    private func roundedAvatar(_ image: UIImage, size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).addClip()
            let scale = max(size.width / image.size.width, size.height / image.size.height)
            let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let origin = CGPoint(x: (size.width - drawSize.width) / 2, y: (size.height - drawSize.height) / 2)
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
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
