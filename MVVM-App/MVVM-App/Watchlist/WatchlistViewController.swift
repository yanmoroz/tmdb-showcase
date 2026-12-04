import UIKit
import DomainKit
import PresentationKit

/// The same grid and the same `MovieCell` as the movies list, without the
/// inputs. It draws ``WatchlistViewModel/state`` and reports what the reader does.
final class WatchlistViewController: UIViewController {
    private let viewModel: WatchlistViewModel
    private let makeDetails: (Movie) -> UIViewController

    private var items: [MovieCell.Model] = []
    private var renderedOverlay: WatchlistViewState.Overlay?
    private var shownToast: Toast?

    private lazy var collectionView = makeCollectionView()

    init(viewModel: WatchlistViewModel, makeDetails: @escaping (Movie) -> UIViewController) {
        self.viewModel = viewModel
        self.makeDetails = makeDetails
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable — MVVM-App builds its UI in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Watchlist"
        view.backgroundColor = .systemBackground
        setUpSubviews()

        observeChanges { [weak self] in
            guard let self else { return }
            render(viewModel.state)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel.load()
    }

    // MARK: - Rendering

    private func render(_ state: WatchlistViewState) {
        render(state.items)

        if state.overlay != renderedOverlay {
            renderedOverlay = state.overlay
            setNeedsUpdateContentUnavailableConfiguration()
        }

        if let toast = state.toast, toast != shownToast {
            shownToast = toast
            ToastView.show(toast.message, in: view)
        }
    }

    private func render(_ newItems: [MovieCell.Model]) {
        guard newItems != items else { return }
        let isSameCount = newItems.count == items.count
        items = newItems

        guard !isSameCount else {
            for indexPath in collectionView.indexPathsForVisibleItems {
                (collectionView.cellForItem(at: indexPath) as? MovieCell)?.configure(with: items[indexPath.item])
            }
            return
        }
        collectionView.reloadData()
    }

    // MARK: - Unavailable content

    override func updateContentUnavailableConfiguration(
        using state: UIContentUnavailableConfigurationState
    ) {
        contentUnavailableConfiguration = renderedOverlay.map(configuration(for:))
    }

    private func configuration(for overlay: WatchlistViewState.Overlay) -> UIContentUnavailableConfiguration {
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
                    self?.viewModel.retry()
                }
            }
            return configuration
        }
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

    // MARK: - Navigation

    private func showDetails(for movie: Movie) {
        guard navigationController?.topViewController === self else { return }
        navigationController?.pushViewController(makeDetails(movie), animated: true)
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
                self?.viewModel.toggleWatchlist(at: indexPath.item)
            }
        }
        return cell
    }
}

// MARK: - UICollectionViewDelegate

extension WatchlistViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard let movie = viewModel.movie(at: indexPath.item) else { return }
        showDetails(for: movie)
    }
}
