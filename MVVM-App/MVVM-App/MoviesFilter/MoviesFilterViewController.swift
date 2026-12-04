import UIKit
import PresentationKit

/// Two sections of titles with a tick. Which title, and where the tick sits, is
/// the view model's business.
final class MoviesFilterViewController: UIViewController {
    private enum Section: Int, CaseIterable {
        case genre
        case sort
    }

    private let viewModel: MoviesFilterViewModel

    private var genres: MoviesFilterViewState.Genres = .rows([])
    private var sortRows: [FilterRow] = []

    private lazy var tableView = makeTableView()

    init(viewModel: MoviesFilterViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable — MVVM-App builds its UI in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Filter"
        view.backgroundColor = .systemGroupedBackground
        setUpSubviews()
        setUpNavigationItems()

        viewModel.start()
        observeChanges { [weak self] in
            guard let self else { return }
            render(viewModel.state)
        }
    }

    // MARK: - Rendering

    /// Only the section that changed, and the whole of it rather than the two
    /// rows whose tick moved: at twenty rows the difference is invisible, and the
    /// state does not say which row changed.
    private func render(_ state: MoviesFilterViewState) {
        if state.genres != genres {
            genres = state.genres
            reload(.genre)
        }
        if state.sortRows != sortRows {
            sortRows = state.sortRows
            reload(.sort)
        }
    }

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
                    self?.viewModel.retry()
                }
            }
            return configuration
        }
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
            primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) }
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Apply",
            primaryAction: UIAction { [weak self] _ in
                self?.viewModel.apply()
                self?.dismiss(animated: true)
            }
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
            viewModel.selectGenre(at: indexPath.row)
        case .sort:
            viewModel.selectSort(at: indexPath.row)
        }
    }
}
