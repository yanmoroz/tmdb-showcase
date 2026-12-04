import UIKit
import DomainKit
import PresentationKit

protocol MoviesDisplayLogic: AnyObject {
    func displayFeed(_ viewModel: MoviesScene.Feed.ViewModel)
    func displayItem(_ viewModel: MoviesScene.Item.ViewModel)
    func displayStatus(_ viewModel: MoviesScene.Status.ViewModel)
    func displayInputs(_ viewModel: MoviesScene.Inputs.ViewModel)
    func displayFailure(_ viewModel: MoviesScene.Failure.ViewModel)
}

/// Sends what the reader does to the interactor and draws what the presenter
/// sends back. It holds no query, no page cursor and no `Task`.
final class MoviesViewController: UIViewController {
    private let interactor: any MoviesBusinessLogic
    private let router: any MoviesRoutingLogic

    private var items: [MovieCell.Model] = []
    private var overlay: UIContentUnavailableConfiguration?

    private lazy var collectionView = makeCollectionView()
    private let refreshControl = UIRefreshControl()
    private lazy var filterItem = makeFilterItem()
    private lazy var sourceControl = makeSourceControl()

    init(interactor: any MoviesBusinessLogic, router: any MoviesRoutingLogic) {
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
        title = "Movies"
        view.backgroundColor = .systemBackground
        setUpSubviews()
        setUpSearch()
        navigationItem.titleView = sourceControl
        navigationItem.rightBarButtonItem = filterItem
        interactor.load(MoviesScene.Load.Request())
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        interactor.refreshWatchlist(MoviesScene.RefreshWatchlist.Request())
    }

    // MARK: - Unavailable content

    override func updateContentUnavailableConfiguration(
        using state: UIContentUnavailableConfigurationState
    ) {
        contentUnavailableConfiguration = overlay
    }

    private func setOverlay(_ configuration: UIContentUnavailableConfiguration?) {
        overlay = configuration
        setNeedsUpdateContentUnavailableConfiguration()
    }

    // MARK: - Layout

    private func setUpSubviews() {
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)

        refreshControl.addTarget(self, action: #selector(refreshTriggered), for: .valueChanged)
        collectionView.refreshControl = refreshControl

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

    private func setUpSearch() {
        let searchController = UISearchController(searchResultsController: nil)
        searchController.searchResultsUpdater = self
        // Results are drawn in the same list, so dimming it on focus would hide
        // the very thing the search is filtering.
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Search movies"
        // Film titles are proper nouns in every language TMDB carries, so the
        // keyboard must not second-guess them.
        searchController.searchBar.autocapitalizationType = .none
        searchController.searchBar.autocorrectionType = .no

        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = true
    }

    private func makeSourceControl() -> UISegmentedControl {
        let sources = MoviesFilter.Source.allCases
        let control = UISegmentedControl(items: sources.map(\.title))
        control.selectedSegmentIndex = 0

        control.addAction(
            UIAction { [weak self, weak control] _ in
                guard let control, control.selectedSegmentIndex != UISegmentedControl.noSegment else { return }
                self?.interactor.selectSource(
                    MoviesScene.SelectSource.Request(source: sources[control.selectedSegmentIndex])
                )
            },
            for: .valueChanged
        )
        return control
    }

    private func makeFilterItem() -> UIBarButtonItem {
        UIBarButtonItem(
            image: UIImage(systemName: "line.3.horizontal.decrease.circle"),
            primaryAction: UIAction { [weak self] _ in self?.router.routeToFilter() }
        )
    }

    @objc private func refreshTriggered() {
        interactor.load(MoviesScene.Load.Request())
    }

    private func scrollToTop() {
        // `.zero` is not the top: the search bar and safe area push it down by
        // the adjusted inset.
        collectionView.setContentOffset(
            CGPoint(x: 0, y: -collectionView.adjustedContentInset.top),
            animated: false
        )
    }
}

// MARK: - MoviesDisplayLogic

extension MoviesViewController: MoviesDisplayLogic {
    func displayFeed(_ viewModel: MoviesScene.Feed.ViewModel) {
        items = viewModel.items
        // reloadData rather than insertItems: a batch update needs the collection
        // view to have recounted itself after the previous reloadData. Between
        // pull-to-refresh and the network response a layout pass may not happen,
        // and insertItems then trips Invalid_Batch_Updates. Content only grows at
        // the end, and reloadData keeps contentOffset.
        collectionView.reloadData()

        if viewModel.scrollsToTop {
            scrollToTop()
        }

        // willDisplay already fired for every cell near the end while the page
        // was in flight, and found a load in progress. The interactor cannot ask
        // what is on screen, so the view says it again — or the list stalls at the
        // bottom with no new cell left to ask for the next page. Nothing on screen
        // means no reader to run out of items, so an empty page pulls nothing.
        if let last = collectionView.indexPathsForVisibleItems.map(\.item).max() {
            interactor.loadMore(MoviesScene.LoadMore.Request(item: last))
        }
    }

    func displayItem(_ viewModel: MoviesScene.Item.ViewModel) {
        guard items.indices.contains(viewModel.index) else { return }
        items[viewModel.index] = viewModel.model

        // One cell, in place. A batch update here would meet the same recount
        // problem `displayFeed(_:)` documents.
        let indexPath = IndexPath(item: viewModel.index, section: 0)
        guard let cell = collectionView.cellForItem(at: indexPath) as? MovieCell else { return }
        cell.configure(with: viewModel.model)
    }

    func displayStatus(_ viewModel: MoviesScene.Status.ViewModel) {
        if !viewModel.isLoading {
            refreshControl.endRefreshing()
        }
        setOverlay(viewModel.overlay.map(configuration(for:)))
    }

    func displayInputs(_ viewModel: MoviesScene.Inputs.ViewModel) {
        sourceControl.isEnabled = viewModel.isSourceEnabled
        filterItem.isEnabled = viewModel.isFilterEnabled
    }

    func displayFailure(_ viewModel: MoviesScene.Failure.ViewModel) {
        ToastView.show(viewModel.message, in: view)
    }

    private func configuration(for overlay: MoviesScene.Status.Overlay) -> UIContentUnavailableConfiguration {
        switch overlay {
        case .loading:
            return .loading()

        // The first-party search preset writes its own text, localised to the
        // device — the reason a bespoke empty-state view was dropped earlier.
        case .empty(isSearch: true):
            return .search()

        case .empty(isSearch: false):
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "film")
            configuration.text = "No movies"
            configuration.secondaryText = "Nothing to show here."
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
                    self?.interactor.load(MoviesScene.Load.Request())
                }
            }
            return configuration
        }
    }
}

// MARK: - UICollectionViewDataSource

extension MoviesViewController: UICollectionViewDataSource {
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
                self?.interactor.toggleWatchlist(MoviesScene.ToggleWatchlist.Request(item: indexPath.item))
            }
        }
        return cell
    }
}

// MARK: - UISearchResultsUpdating

extension MoviesViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        interactor.search(MoviesScene.Search.Request(text: searchController.searchBar.text ?? ""))
    }
}

// MARK: - UICollectionViewDelegate

extension MoviesViewController: UICollectionViewDelegate {
    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        interactor.loadMore(MoviesScene.LoadMore.Request(item: indexPath.item))
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        router.routeToMovieDetails(at: indexPath.item)
    }
}
