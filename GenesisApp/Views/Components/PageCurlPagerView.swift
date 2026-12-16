import SwiftUI
import UIKit

@MainActor
public struct PageCurlPagerView<PageContent: View>: UIViewControllerRepresentable {
    @Binding public var currentPage: Int
    public let minPage: Int
    public let totalPages: Int
    public let isRightToLeft: Bool
    public let allowsSwipe: Bool
    public let contentVersion: Int
    public let backgroundColor: UIColor
    public let onTap: (CGPoint, CGFloat) -> Void
    @ViewBuilder public let content: (Int) -> PageContent

    public init(
        currentPage: Binding<Int>,
        minPage: Int = 1,
        totalPages: Int,
        isRightToLeft: Bool,
        allowsSwipe: Bool,
        contentVersion: Int = 0,
        backgroundColor: UIColor,
        onTap: @escaping (CGPoint, CGFloat) -> Void,
        @ViewBuilder content: @escaping (Int) -> PageContent
    ) {
        self._currentPage = currentPage
        self.minPage = minPage
        self.totalPages = max(minPage, totalPages)
        self.isRightToLeft = isRightToLeft
        self.allowsSwipe = allowsSwipe
        self.contentVersion = contentVersion
        self.backgroundColor = backgroundColor
        self.onTap = onTap
        self.content = content
    }

    public func makeCoordinator() -> PageCurlCoordinator {
        PageCurlCoordinator(
            minPage: minPage,
            totalPages: totalPages,
            isRightToLeft: isRightToLeft,
            renderPage: { page in AnyView(content(page)) },
            onPageChanged: { page in currentPage = page },
            onTap: onTap
        )
    }

    public func makeUIViewController(context: Context) -> UIPageViewController {
        let controller = UIPageViewController(
            transitionStyle: .pageCurl,
            navigationOrientation: .horizontal,
            options: nil
        )
        controller.view.backgroundColor = backgroundColor
        controller.dataSource = context.coordinator
        controller.delegate = context.coordinator

        for gr in controller.gestureRecognizers {
            if gr is UITapGestureRecognizer {
                gr.isEnabled = false
            } else if let pan = gr as? UIPanGestureRecognizer {
                pan.isEnabled = allowsSwipe
            }
        }

        let tapGR = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(PageCurlCoordinator.handleTap(_:))
        )
        tapGR.cancelsTouchesInView = false
        tapGR.delegate = context.coordinator
        for gr in controller.gestureRecognizers {
            if let pan = gr as? UIPanGestureRecognizer {
                tapGR.require(toFail: pan)
            }
        }
        controller.view.addGestureRecognizer(tapGR)

        let startPage = max(minPage, min(totalPages, currentPage))
        context.coordinator.displayedPage = startPage
        context.coordinator.lastKnownMinPage = minPage
        context.coordinator.lastKnownTotalPages = totalPages
        let initialVC = context.coordinator.makePageController(for: startPage)
        controller.setViewControllers([initialVC], direction: .forward, animated: false)
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIPageViewController, context: Context) {
        let coord = context.coordinator
        coord.minPage = minPage
        coord.totalPages = totalPages
        coord.isRightToLeft = isRightToLeft
        coord.renderPage = { page in AnyView(content(page)) }
        coord.onPageChanged = { page in currentPage = page }
        coord.onTap = onTap

        uiViewController.view.backgroundColor = backgroundColor

        for gr in uiViewController.gestureRecognizers {
            if gr is UITapGestureRecognizer {
                gr.isEnabled = false
            } else if let pan = gr as? UIPanGestureRecognizer {
                pan.isEnabled = allowsSwipe
            }
        }

        let clamped = max(minPage, min(totalPages, currentPage))
        if (clamped != coord.displayedPage || coord.lastKnownTotalPages != totalPages || coord.lastKnownMinPage != minPage) && !coord.isTransitioning {
            let goingForward = clamped >= coord.displayedPage
            let direction: UIPageViewController.NavigationDirection
            if isRightToLeft {
                direction = goingForward ? .reverse : .forward
            } else {
                direction = goingForward ? .forward : .reverse
            }
            coord.displayedPage = clamped
            coord.lastKnownMinPage = minPage
            coord.lastKnownTotalPages = totalPages
            let targetVC = coord.makePageController(for: clamped)
            uiViewController.setViewControllers([targetVC], direction: direction, animated: false)
        } else if !coord.isTransitioning,
                  let activeVC = uiViewController.viewControllers?.first as? CurlPageHostingController,
                  activeVC.pageNumber == clamped {
            // Re-render current visible page immediately when async image / loader state updates
            activeVC.rootView = coord.renderPage(clamped)
        }
    }
}

@MainActor
private final class CurlPageHostingController: UIHostingController<AnyView> {
    let pageNumber: Int

    init(pageNumber: Int, rootView: AnyView) {
        self.pageNumber = pageNumber
        super.init(rootView: rootView)
        self.view.backgroundColor = .clear
        self.safeAreaRegions = []
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

@MainActor
public final class PageCurlCoordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate, UIGestureRecognizerDelegate {
    var minPage: Int
    var totalPages: Int
    var isRightToLeft: Bool
    var renderPage: (Int) -> AnyView
    var onPageChanged: (Int) -> Void
    var onTap: (CGPoint, CGFloat) -> Void
    var displayedPage: Int = 1
    var lastKnownMinPage: Int = 1
    var lastKnownTotalPages: Int = 1
    var isTransitioning: Bool = false

    init(
        minPage: Int,
        totalPages: Int,
        isRightToLeft: Bool,
        renderPage: @escaping (Int) -> AnyView,
        onPageChanged: @escaping (Int) -> Void,
        onTap: @escaping (CGPoint, CGFloat) -> Void
    ) {
        self.minPage = minPage
        self.totalPages = totalPages
        self.isRightToLeft = isRightToLeft
        self.renderPage = renderPage
        self.onPageChanged = onPageChanged
        self.onTap = onTap
    }

    func makePageController(for page: Int) -> UIViewController {
        CurlPageHostingController(pageNumber: page, rootView: renderPage(page))
    }

    @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended, let view = recognizer.view else { return }
        let location = recognizer.location(in: view)
        onTap(location, view.bounds.width)
    }

    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    public func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerBefore viewController: UIViewController
    ) -> UIViewController? {
        guard let pageVC = viewController as? CurlPageHostingController else { return nil }
        let nextIndex = isRightToLeft ? pageVC.pageNumber + 1 : pageVC.pageNumber - 1
        guard nextIndex >= minPage && nextIndex <= totalPages else { return nil }
        return makePageController(for: nextIndex)
    }

    public func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerAfter viewController: UIViewController
    ) -> UIViewController? {
        guard let pageVC = viewController as? CurlPageHostingController else { return nil }
        let nextIndex = isRightToLeft ? pageVC.pageNumber - 1 : pageVC.pageNumber + 1
        guard nextIndex >= minPage && nextIndex <= totalPages else { return nil }
        return makePageController(for: nextIndex)
    }

    public func pageViewController(
        _ pageViewController: UIPageViewController,
        willTransitionTo pendingViewControllers: [UIViewController]
    ) {
        isTransitioning = true
    }

    public func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        isTransitioning = false
        if completed, let active = pageViewController.viewControllers?.first as? CurlPageHostingController {
            displayedPage = active.pageNumber
            onPageChanged(active.pageNumber)
        }
    }
}
