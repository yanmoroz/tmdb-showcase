import UIKit
import DomainKit
import PresentationKit

/// Draws ``MoviesViewModel/state`` and reports what the reader does. It holds
/// no query, no page cursor and no `Task` — only what it last drew, so a render
/// can skip what did not change.
final class MoviesViewController: UIViewController {
    private let viewModel: MoviesViewModel
    /// Composition supplies the destination; this controller supplies the
    /// presentation.
    private let makeFilter: (MoviesFilter, @escaping (MoviesFilter) -> Void) -> UIViewController
    private let makeDetails: (Movie) -> UIViewController

    private var items: [MovieCell.Model] = []
    private var renderedOverlay: MoviesViewState.Overlay?
    private var renderedQuery: MoviesQuery?
    private var shownToast: Toast?

    private lazy var collectionView = makeCollectionView()
    private let refreshControl = UIRefreshControl()
    private lazy var filterItem = makeFilterItem()
    private lazy var sourceControl = makeSourceControl()

    init(
        viewModel: MoviesViewModel,
        makeFilter: @escaping (MoviesFilter, @escaping (MoviesFilter) -> Void) -> UIViewController,
        makeDetails: @escaping (Movie) -> UIViewController
    ) {
        self.viewModel = viewModel
        self.makeFilter = makeFilter
        self.makeDetails = makeDetails
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable — MVVM-App builds its UI in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Movies"
        view.backgroundColor = .systemBackground
        setUpSubviews()
        setUpSearch()
        navigationItem.titleView = sourceControl
        navigationItem.rightBarButtonItem = filterItem

        viewModel.start()
        observeChanges { [weak self] in
            guard let self else { return }
            render(viewModel.state)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel.refreshWatchlist()
    }

    // MARK: - Rendering

    private func render(_ state: MoviesViewState) {
        render(state.items)

        if state.query != renderedQuery {
            renderedQuery = state.query
            scrollToTop()
        }

        if state.overlay != renderedOverlay {
            renderedOverlay = state.overlay
            setNeedsUpdateContentUnavailableConfiguration()
        }

        sourceControl.isEnabled = state.isSourceEnabled
        filterItem.isEnabled = state.isFilterEnabled

        if !state.isLoading, refreshControl.isRefreshing {
            refreshControl.endRefreshing()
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
            // A mark that flipped, most often. The cells on screen are
            // reconfigured in place; the rest pick the model up when dequeued.
            for indexPath in collectionView.indexPathsForVisibleItems {
                (collectionView.cellForItem(at: indexPath) as? MovieCell)?.configure(with: items[indexPath.item])
            }
            return
        }

        // reloadData rather than insertItems: a batch update needs the collection
        // view to have recounted itself after the previous reloadData. Between
        // pull-to-refresh and the network response a layout pass may not happen,
        // and insertItems then trips Invalid_Batch_Updates. Content only grows at
        // the end, and reloadData keeps contentOffset.
        collectionView.reloadData()

        // willDisplay already fired for every cell near the end while the page
        // was in flight, and found a load in progress. The view model cannot ask
        // what is on screen, so the view says it again — or the list stalls at
        // the bottom with no new cell left to ask for the next page. Deferred,
        // because a change made inside a render lands before tracking re-arms
        // and would never be drawn.
        Task { [weak self] in
            self?.reportLastVisibleItem()
        }
    }

    /// Nothing on screen means no reader to run out of items, so a page that came
    /// back empty does not pull the next one on its own.
    private func reportLastVisibleItem() {
        guard let last = collectionView.indexPathsForVisibleItems.map(\.item).max() else { return }
        viewModel.willDisplayItem(at: last)
    }

    private func scrollToTop() {
        // `.zero` is not the top: the search bar and safe area push it down by
        // the adjusted inset.
        collectionView.setContentOffset(
            CGPoint(x: 0, y: -collectionView.adjustedContentInset.top),
            animated: false
        )
    }

    // MARK: - Unavailable content

    override func updateContentUnavailableConfiguration(
        using state: UIContentUnavailableConfigurationState
    ) {
        contentUnavailableConfiguration = renderedOverlay.map(configuration(for:))
    }

    private func configuration(for overlay: MoviesViewState.Overlay) -> UIContentUnavailableConfiguration {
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
                self?.viewModel.selectSource(sources[control.selectedSegmentIndex])
            },
            for: .valueChanged
        )
        return control
    }

    private func makeFilterItem() -> UIBarButtonItem {
        UIBarButtonItem(
            image: UIImage(systemName: "line.3.horizontal.decrease.circle"),
            primaryAction: UIAction { [weak self] _ in self?.showFilter() }
        )
    }

    @objc private func refreshTriggered() {
        viewModel.refresh()
    }

    // MARK: - Navigation

    private func showFilter() {
        guard presentedViewController == nil else { return }

        let filter = makeFilter(viewModel.filter) { [weak self] filter in
            self?.viewModel.applyFilter(filter)
        }
        present(UINavigationController(rootViewController: filter), animated: true)
    }

    private func showDetails(for movie: Movie) {
        guard navigationController?.topViewController === self else { return }
        navigationController?.pushViewController(makeDetails(movie), animated: true)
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
                self?.viewModel.toggleWatchlist(at: indexPath.item)
            }
        }
        return cell
    }
}

// MARK: - UISearchResultsUpdating

extension MoviesViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        viewModel.searchTextChanged(searchController.searchBar.text ?? "")
    }
}

// MARK: - UICollectionViewDelegate

extension MoviesViewController: UICollectionViewDelegate {
    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        viewModel.willDisplayItem(at: indexPath.item)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard let movie = viewModel.movie(at: indexPath.item) else { return }
        showDetails(for: movie)
    }
}
