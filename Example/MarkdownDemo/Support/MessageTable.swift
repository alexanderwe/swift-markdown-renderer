import SwiftUI

#if canImport(UIKit)
import UIKit

/// A `UITableView` whose cells host the SwiftUI view.
struct MessageTable: UIViewControllerRepresentable {
    // MARK: - Public Properties
    let messages: [ChatMessage]

    // MARK: - Methods
    func makeUIViewController(context _: Context) -> MessageTableViewController {
        MessageTableViewController(messages: messages)
    }

    func updateUIViewController(_: MessageTableViewController, context _: Context) {}
}

final class MessageTableViewController: UITableViewController {
    // MARK: - Private Properties
    private static let cellIdentifier = "message"

    private let messages: [ChatMessage]

    // MARK: - Initializers
    init(messages: [ChatMessage]) {
        self.messages = messages
        super.init(style: .plain)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("This view controller is only created in code.")
    }

    // MARK: - Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellIdentifier)
        // Rows have a fixed height on tvOS if nothing else is set.
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 80
        #if !os(tvOS)
        tableView.separatorStyle = .none
        tableView.allowsSelection = false
        #endif
    }

    override func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        messages.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellIdentifier, for: indexPath)
        let message = messages[indexPath.row]
        cell.contentConfiguration = UIHostingConfiguration {
            MessageRow(message)
        }
        #if os(tvOS)
        // The standard focus effect is a white background, on which white text cannot be read.
        cell.focusStyle = .custom
        cell.backgroundConfiguration = .clear()
        #endif
        return cell
    }
}
#else
import AppKit

/// An `NSTableView` whose cells host the SwiftUI view.
struct MessageTable: NSViewRepresentable {
    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        // MARK: - Public Properties
        static let columnIdentifier = NSUserInterfaceItemIdentifier("message")

        // MARK: - Private Properties
        private let messages: [ChatMessage]

        // MARK: - Initializers
        init(messages: [ChatMessage]) {
            self.messages = messages
        }

        // MARK: - Methods
        func numberOfRows(in _: NSTableView) -> Int {
            messages.count
        }

        func tableView(_ tableView: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
            let content = MessageRow(messages[row]).padding(.vertical, 8)
            if let view = tableView.makeView(withIdentifier: Self.columnIdentifier, owner: nil) as? NSHostingView<AnyView> {
                view.rootView = AnyView(content)
                return view
            }
            let view = NSHostingView(rootView: AnyView(content))
            view.identifier = Self.columnIdentifier
            return view
        }
    }

    // MARK: - Public Properties
    let messages: [ChatMessage]

    // MARK: - Methods
    func makeCoordinator() -> Coordinator {
        Coordinator(messages: messages)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let tableView = NSTableView()
        tableView.addTableColumn(NSTableColumn(identifier: Coordinator.columnIdentifier))
        tableView.headerView = nil
        tableView.usesAutomaticRowHeights = true
        tableView.selectionHighlightStyle = .none
        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator

        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        return scrollView
    }

    func updateNSView(_: NSScrollView, context _: Context) {}
}
#endif
