import UIKit
import DomainKit
import PresentationKit

protocol WatchlistDisplayLogic: AnyObject {
    func displayFeed(_ viewModel: WatchlistScene.Feed.ViewModel)
    func displayItem(_ viewModel: WatchlistScene.Item.ViewModel)
    func displayStatus(_ viewModel: WatchlistScene.Status.ViewModel)
    func displayFailure(_ viewModel: WatchlistScene.Failure.ViewModel)
}

/// The same grid and the same `MovieCell` as the movies list, without the
/// inputs.
final class WatchlistViewController: UIViewController {
    private let interactor: any WatchlistBusinessLogic
    private let router: any WatchlistRoutingLogic

    private var items: [MovieCell.Model] = []
    private var overlay: UIContentUnavailableConfiguration?

    private lazy var collectionView = makeCollectionView()

    init(interactor: any WatchlistBusinessLogic, router: any WatchlistRoutingLogic) {
        self.interactor = interactor
        self.router = router
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable — VIP-App builds its UI in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Watchlist"
        view.backgroundColor = .systemBackground
        setUpSubviews()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        interactor.load(WatchlistScene.Load.Request())
    }

    override func updateContentUnavailableConfiguration(
        using state: UIContentUnavailableConfigurationState
    ) {
        contentUnavailableConfiguration = overlay
    }

    // MARK: - Layout

    private func setUpSubviews() {
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func makeCollectionView() -> UICollectionView {
        let collectionView = MovieGrid.makeCollectionView()
        collectionView.dataSource = self
        collectionView.delegate = self
        return collectionView
    }

    private func configuration(for overlay: WatchlistScene.Status.Overlay) -> UIContentUnavailableConfiguration {
        switch overlay {
        case .loading:
            return .loading()

        case .empty:
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "bookmark")
            configuration.text = "Nothing saved yet"
            configuration.secondaryText = "Bookmark a film and it turns up here."
            return configuration

        case .failure(let message, let retry):
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "exclamationmark.triangle")
            configuration.text = "Couldn't load"
            configuration.secondaryText = message

            if retry {
                var button = UIButton.Configuration.borderless()
                button.title = "Retry"
                configuration.button = button
                configuration.buttonProperties.primaryAction = UIAction { [weak self] _ in
                    self?.interactor.load(WatchlistScene.Load.Request())
                }
            }
            return configuration
        }
    }
}

// MARK: - WatchlistDisplayLogic

extension WatchlistViewController: WatchlistDisplayLogic {
    func displayFeed(_ viewModel: WatchlistScene.Feed.ViewModel) {
        items = viewModel.items
        collectionView.reloadData()
    }

    func displayItem(_ viewModel: WatchlistScene.Item.ViewModel) {
        guard items.indices.contains(viewModel.index) else { return }
        items[viewModel.index] = viewModel.model

        let indexPath = IndexPath(item: viewModel.index, section: 0)
        guard let cell = collectionView.cellForItem(at: indexPath) as? MovieCell else { return }
        cell.configure(with: viewModel.model)
    }

    func displayStatus(_ viewModel: WatchlistScene.Status.ViewModel) {
        overlay = viewModel.overlay.map(configuration(for:))
        setNeedsUpdateContentUnavailableConfiguration()
    }

    func displayFailure(_ viewModel: WatchlistScene.Failure.ViewModel) {
        ToastView.show(viewModel.message, in: view)
    }
}

// MARK: - UICollectionViewDataSource

extension WatchlistViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: MovieCell.reuseIdentifier,
            for: indexPath
        )
        if let cell = cell as? MovieCell {
            cell.configure(with: items[indexPath.item])
            cell.onToggleWatchlist = { [weak self] in
                self?.interactor.toggleWatchlist(WatchlistScene.ToggleWatchlist.Request(item: indexPath.item))
            }
        }
        return cell
    }
}

// MARK: - UICollectionViewDelegate

extension WatchlistViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        router.routeToMovieDetails(at: indexPath.item)
    }
}
