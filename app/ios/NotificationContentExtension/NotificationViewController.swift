import Combine
import SwiftUI
import UIKit
import UserNotifications
import UserNotificationsUI

final class NotificationViewController: UIViewController, UNNotificationContentExtension {
    private let model = NotificationContentModel()
    private lazy var hosting = UIHostingController(rootView: NotificationContentView(model: model))
    private var cancellable: AnyCancellable?

    override func viewDidLoad() {
        super.viewDidLoad()
        AppFonts.registerIfNeeded()
        DispatchQueue.global(qos: .userInitiated).async { _ = RegionGeometry.bundled }
        hosting.view.backgroundColor = .clear
        addChild(hosting)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hosting.view)
        NSLayoutConstraint.activate([
            hosting.view.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        hosting.didMove(toParent: self)
        // objectWillChange は値が変わる前に届く。SwiftUI が新しい内容を反映してから測り直す。
        cancellable = model.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.remeasure() }
            }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateContentSize()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        model.stop()
    }

    func didReceive(_ notification: UNNotification) {
        model.receive(NotificationPayload(content: notification.request.content))
    }

    private func remeasure() {
        hosting.view.setNeedsLayout()
        hosting.view.layoutIfNeeded()
        updateContentSize()
    }

    // 地図は固有の大きさを持たないため、幅を与えて高さを測る。
    private func updateContentSize() {
        let width = view.bounds.width
        guard width > 0 else { return }
        let height = hosting.sizeThatFits(
            in: CGSize(width: width, height: .greatestFiniteMagnitude)
        ).height.rounded(.up)
        guard height > 0, preferredContentSize.height != height else { return }
        preferredContentSize = CGSize(width: width, height: height)
    }
}
