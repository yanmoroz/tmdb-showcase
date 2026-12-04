import UIKit
import PresentationKit

protocol MoviesFilterDisplayLogic: AnyObject {
    func displayGenres(_ viewModel: MoviesFilterScene.Genres.ViewModel)
    func displaySort(_ viewModel: MoviesFilterScene.Sort.ViewModel)
}

/// Two sections of titles with a tick. Which title, and where the tick sits, is
/// the presenter's business; what Apply and Cancel do is the router's.
final class MoviesFilterViewController: UIViewController {
    private enum Section: Int, CaseIterable {
        case genre
        case sort
    }

    private let interactor: any MoviesFilterBusinessLogic
    private let router: any MoviesFilterRoutingLogic

    private var genres: MoviesFilterScene.Genres.ViewModel = .rows([])
    private var sortRows: [FilterRow] = []

    private lazy var tableView = makeTableView()

    init(interactor: any MoviesFilterBusinessLogic, router: any MoviesFilterRoutingLogic) {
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
        title = "Filter"
        view.backgroundColor = .systemGroupedBackground
        setUpSubviews()
        setUpNavigationItems()
        interactor.loadGenres(MoviesFilterScene.LoadGenres.Request())
    }

    // MARK: - Layout

    private func setUpSubviews() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func setUpNavigationItems() {
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            systemItem: .cancel,
            primaryAction: UIAction { [weak self] _ in self?.router.routeBack() }
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Apply",
            primaryAction: UIAction { [weak self] _ in self?.router.routeBackApplying() }
        )
    }

    private func makeTableView() -> UITableView {
        let tableView = UITableView(frame: .zero, style: .insetGrouped)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellIdentifier)
        tableView.dataSource = self
        tableView.delegate = self
        return tableView
    }

    private static let cellIdentifier = "FilterCell"

    /// The whole section rather than the two rows whose tick moved: at twenty
    /// rows the difference is invisible, and the presenter sends rows without
    /// saying which changed.
    private func reload(_ section: Section) {
        guard tableView.numberOfSections > section.rawValue else {
            tableView.reloadData()
            return
        }
        tableView.reloadSections(IndexSet(integer: section.rawValue), with: .none)
    }

    private func statusConfiguration() -> UIContentUnavailableConfiguration? {
        switch genres {
        case .rows:
            return nil

        case .loading:
            return .loading()

        case .failure(let message, let retry):
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "exclamationmark.triangle")
            configuration.text = "Couldn't load genres"
            configuration.secondaryText = message

            if retry {
                var button = UIButton.Configuration.borderless()
                button.title = "Retry"
                configuration.button = button
                configuration.buttonProperties.primaryAction = UIAction { [weak self] _ in
                    self?.interactor.loadGenres(MoviesFilterScene.LoadGenres.Request())
                }
            }
            return configuration
        }
    }
}

// MARK: - MoviesFilterDisplayLogic

extension MoviesFilterViewController: MoviesFilterDisplayLogic {
    func displayGenres(_ viewModel: MoviesFilterScene.Genres.ViewModel) {
        genres = viewModel
        reload(.genre)
    }

    func displaySort(_ viewModel: MoviesFilterScene.Sort.ViewModel) {
        sortRows = viewModel.rows
        reload(.sort)
    }
}

// MARK: - UITableViewDataSource

extension MoviesFilterViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section.allCases[section] {
        case .genre:
            if case .rows(let rows) = genres { rows.count } else { 1 }
        case .sort:
            sortRows.count
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section.allCases[section] {
        case .genre: "Genre"
        case .sort: "Sort"
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellIdentifier, for: indexPath)

        if Section.allCases[indexPath.section] == .genre, let status = statusConfiguration() {
            cell.contentConfiguration = status
            cell.accessoryType = .none
            cell.selectionStyle = .none
            return cell
        }

        let row = switch Section.allCases[indexPath.section] {
        case .genre: genreRow(at: indexPath.row)
        case .sort: sortRows[indexPath.row]
        }

        var content = cell.defaultContentConfiguration()
        content.text = row.title
        cell.contentConfiguration = content
        cell.accessoryType = row.isChecked ? .checkmark : .none
        cell.selectionStyle = .default
        return cell
    }

    private func genreRow(at index: Int) -> FilterRow {
        guard case .rows(let rows) = genres else {
            preconditionFailure("A genre row was asked for while the section shows a status")
        }
        return rows[index]
    }
}

// MARK: - UITableViewDelegate

extension MoviesFilterViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        switch Section.allCases[indexPath.section] {
        case .genre:
            guard case .rows = genres else { return }
            interactor.selectGenre(MoviesFilterScene.SelectGenre.Request(index: indexPath.row))
        case .sort:
            interactor.selectSort(MoviesFilterScene.SelectSort.Request(index: indexPath.row))
        }
    }
}
