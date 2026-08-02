import UIKit
import Capacitor
import WebKit

enum AppTab: Int, CaseIterable {
    case board
    case cube
    case game
    case settings

    var identifier: String {
        switch self {
        case .board: return "board"
        case .cube: return "cube"
        case .game: return "game"
        case .settings: return "settings"
        }
    }

    var defaultTitle: String {
        switch self {
        case .board: return "盤面"
        case .cube: return "立体"
        case .game: return "ゲーム"
        case .settings: return "設定"
        }
    }

    var systemImageName: String {
        switch self {
        case .board: return "square.grid.3x3.fill"
        case .cube: return "cube.transparent.fill"
        case .game: return "gamecontroller.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

final class AppViewController: CAPBridgeViewController, WKScriptMessageHandler {
    private static let nativeTabsHandlerName = "nativeTabs"

    override func webViewConfiguration(for instanceConfiguration: InstanceConfiguration) -> WKWebViewConfiguration {
        let configuration = super.webViewConfiguration(for: instanceConfiguration)
        let nativeTabsBootstrap = """
        window.__nativeIOSTabs = true;
        function markNativeIOSTabs() {
            document.documentElement?.classList.add('native-ios-tabs');
        }
        markNativeIOSTabs();
        document.addEventListener('DOMContentLoaded', markNativeIOSTabs, { once: true });
        """

        configuration.userContentController.addUserScript(
            WKUserScript(source: nativeTabsBootstrap, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        configuration.userContentController.add(
            WeakScriptMessageHandler(delegate: self),
            name: Self.nativeTabsHandlerName
        )
        return configuration
    }

    func selectWebTab(_ tab: AppTab) {
        bridge?.eval(js: "setMobileTab('\(tab.identifier)')")
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.nativeTabsHandlerName,
              let payload = message.body as? [String: Any] else {
            return
        }

        let selectedTab = (payload["selected"] as? String).flatMap { identifier in
            AppTab.allCases.first { $0.identifier == identifier }
        }
        let titles = payload["titles"] as? [String]

        DispatchQueue.main.async { [weak self] in
            (self?.parent as? NativeTabBarController)?.updateTabs(titles: titles, selectedTab: selectedTab)
        }
    }
}

final class NativeTabBarController: UITabBarController, UITabBarControllerDelegate {
    private let appViewController: AppViewController

    init(appViewController: AppViewController) {
        self.appViewController = appViewController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        delegate = self
        viewControllers = AppTab.allCases.map { tab in
            let viewController: UIViewController
            if tab == .board {
                viewController = appViewController
            } else {
                viewController = UIViewController()
                viewController.view.backgroundColor = .clear
            }

            viewController.tabBarItem = UITabBarItem(
                title: tab.defaultTitle,
                image: UIImage(systemName: tab.systemImageName),
                tag: tab.rawValue
            )
            return viewController
        }

        tabBar.tintColor = UIColor(red: 0.22, green: 0.91, blue: 1.0, alpha: 1.0)
        tabBar.unselectedItemTintColor = .secondaryLabel
        appViewController.extendedLayoutIncludesOpaqueBars = true

        if #available(iOS 26.0, *) {
            tabBarMinimizeBehavior = .onScrollDown
        }
    }

    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        guard let index = viewControllers?.firstIndex(where: { $0 === viewController }),
              let tab = AppTab(rawValue: index) else {
            return false
        }

        select(tab, notifyWebView: true)
        return false
    }

    func updateTabs(titles: [String]?, selectedTab: AppTab?) {
        if let titles, titles.count == AppTab.allCases.count {
            for (index, title) in titles.enumerated() {
                viewControllers?[index].tabBarItem.title = title
            }
        }

        if let selectedTab {
            select(selectedTab, notifyWebView: false)
        }
    }

    private func select(_ tab: AppTab, notifyWebView: Bool) {
        guard let item = viewControllers?[tab.rawValue].tabBarItem else {
            return
        }

        tabBar.selectedItem = item
        if notifyWebView {
            appViewController.selectWebTab(tab)
        }
    }
}

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        if let appViewController = window?.rootViewController as? AppViewController {
            window?.rootViewController = NativeTabBarController(appViewController: appViewController)
        }
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {
        // Sent when the application is about to move from active to inactive state. This can occur for certain types of temporary interruptions (such as an incoming phone call or SMS message) or when the user quits the application and it begins the transition to the background state.
        // Use this method to pause ongoing tasks, disable timers, and invalidate graphics rendering callbacks. Games should use this method to pause the game.
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate: when the user quits.
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        // Called as part of the transition from the background to the active state; here you can undo many of the changes made on entering the background.
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // Restart any tasks that were paused (or not yet started) while the application was inactive. If the application was previously in the background, optionally refresh the user interface.
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also applicationDidEnterBackground:.
    }

    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        // Called when the app was launched with a url. Feel free to add additional processing here,
        // but if you want the App API to support tracking app url opens, make sure to keep this call
        return ApplicationDelegateProxy.shared.application(app, open: url, options: options)
    }

    func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        // Called when the app was launched with an activity, including Universal Links.
        // Feel free to add additional processing here, but if you want the App API to support
        // tracking app url opens, make sure to keep this call
        return ApplicationDelegateProxy.shared.application(application, continue: userActivity, restorationHandler: restorationHandler)
    }

}
