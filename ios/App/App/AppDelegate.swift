import UIKit
import Capacitor
import WebKit

private enum NativeTheme: String {
    case neon
    case minimal
    case paper

    private static let storageKey = "cubeGamesNativeTheme"

    static var stored: NativeTheme {
        guard let identifier = UserDefaults.standard.string(forKey: storageKey) else {
            return .neon
        }
        return NativeTheme(rawValue: identifier) ?? .neon
    }

    var backgroundColor: UIColor {
        switch self {
        case .neon: return UIColor(red: 7 / 255, green: 9 / 255, blue: 22 / 255, alpha: 1)
        case .minimal: return UIColor(red: 246 / 255, green: 247 / 255, blue: 249 / 255, alpha: 1)
        case .paper: return UIColor(red: 251 / 255, green: 246 / 255, blue: 237 / 255, alpha: 1)
        }
    }

    var backdropGradientColors: [CGColor] {
        switch self {
        case .neon:
            return [
                UIColor(red: 9 / 255, green: 16 / 255, blue: 34 / 255, alpha: 1).cgColor,
                UIColor(red: 19 / 255, green: 20 / 255, blue: 45 / 255, alpha: 1).cgColor
            ]
        case .minimal:
            return [
                UIColor(red: 246 / 255, green: 247 / 255, blue: 249 / 255, alpha: 1).cgColor,
                UIColor(red: 237 / 255, green: 241 / 255, blue: 245 / 255, alpha: 1).cgColor
            ]
        case .paper:
            return [
                UIColor(red: 251 / 255, green: 246 / 255, blue: 237 / 255, alpha: 1).cgColor,
                UIColor(red: 243 / 255, green: 236 / 255, blue: 222 / 255, alpha: 1).cgColor
            ]
        }
    }

    var selectedColor: UIColor {
        switch self {
        case .neon: return UIColor(red: 56 / 255, green: 232 / 255, blue: 255 / 255, alpha: 1)
        case .minimal: return UIColor(red: 24 / 255, green: 119 / 255, blue: 166 / 255, alpha: 1)
        case .paper: return UIColor(red: 40 / 255, green: 124 / 255, blue: 116 / 255, alpha: 1)
        }
    }

    var unselectedColor: UIColor {
        switch self {
        case .neon: return UIColor(red: 158 / 255, green: 177 / 255, blue: 191 / 255, alpha: 1)
        case .minimal: return UIColor(red: 97 / 255, green: 112 / 255, blue: 128 / 255, alpha: 1)
        case .paper: return UIColor(red: 109 / 255, green: 118 / 255, blue: 111 / 255, alpha: 1)
        }
    }

    var statusBarStyle: UIStatusBarStyle {
        self == .neon ? .lightContent : .darkContent
    }

    func store() {
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }
}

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
    fileprivate weak var nativeTabBarController: NativeTabBarController?

    override func capacitorDidLoad() {
        super.capacitorDidLoad()

        applyTheme(.stored)

        guard let userContentController = webView?.configuration.userContentController else {
            return
        }

        let nativeTabsBootstrap = """
        window.__nativeIOSTabs = true;
        function markNativeIOSTabs() {
            document.documentElement?.classList.add('native-ios-tabs');
        }
        markNativeIOSTabs();
        document.addEventListener('DOMContentLoaded', markNativeIOSTabs, { once: true });
        """

        userContentController.addUserScript(
            WKUserScript(source: nativeTabsBootstrap, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        userContentController.add(
            WeakScriptMessageHandler(delegate: self),
            name: Self.nativeTabsHandlerName
        )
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
        let theme = (payload["theme"] as? String).flatMap(NativeTheme.init(rawValue:))

        DispatchQueue.main.async { [weak self] in
            self?.nativeTabBarController?.updateTabs(titles: titles, selectedTab: selectedTab, theme: theme)
        }
    }

    fileprivate func applyTheme(_ theme: NativeTheme) {
        view.backgroundColor = theme.backgroundColor
        webView?.backgroundColor = theme.backgroundColor
        webView?.scrollView.backgroundColor = theme.backgroundColor
    }
}

private final class NativeTabBackdropViewController: UIViewController {
    private let gradientLayer = CAGradientLayer()

    override func viewDidLoad() {
        super.viewDidLoad()
        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint = CGPoint(x: 1, y: 1)
        view.layer.insertSublayer(gradientLayer, at: 0)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradientLayer.frame = view.bounds
    }

    func applyTheme(_ theme: NativeTheme) {
        loadViewIfNeeded()
        view.backgroundColor = theme.backgroundColor
        gradientLayer.colors = theme.backdropGradientColors
    }
}

final class NativeTabBarController: UITabBarController, UITabBarControllerDelegate {
    private let appViewController: AppViewController
    private let backdropGradientLayer = CAGradientLayer()
    private var currentTheme = NativeTheme.stored

    override var preferredStatusBarStyle: UIStatusBarStyle {
        currentTheme.statusBarStyle
    }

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
        backdropGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        backdropGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        view.layer.insertSublayer(backdropGradientLayer, at: 0)
        viewControllers = AppTab.allCases.map { tab in
            let viewController = NativeTabBackdropViewController()
            viewController.tabBarItem = UITabBarItem(
                title: tab.defaultTitle,
                image: UIImage(systemName: tab.systemImageName),
                tag: tab.rawValue
            )
            return viewController
        }

        appViewController.extendedLayoutIncludesOpaqueBars = true
        appViewController.nativeTabBarController = self
        applyTheme(currentTheme, persist: false)
        moveAppViewController(to: AppTab.board.rawValue)

        if #available(iOS 26.0, *) {
            tabBarMinimizeBehavior = .never
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        backdropGradientLayer.frame = view.bounds
    }

    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        guard let index = viewControllers?.firstIndex(where: { $0 === viewController }),
              let tab = AppTab(rawValue: index) else {
            return false
        }

        moveAppViewController(to: index)
        appViewController.selectWebTab(tab)
        return true
    }

    fileprivate func updateTabs(titles: [String]?, selectedTab: AppTab?, theme: NativeTheme?) {
        if let titles, titles.count == AppTab.allCases.count {
            for (index, title) in titles.enumerated() {
                viewControllers?[index].tabBarItem.title = title
            }
        }

        if let selectedTab {
            select(selectedTab, notifyWebView: false)
        }

        if let theme, theme != currentTheme {
            applyTheme(theme, persist: true)
        }
    }

    private func applyTheme(_ theme: NativeTheme, persist: Bool) {
        currentTheme = theme
        view.backgroundColor = theme.backgroundColor
        view.window?.backgroundColor = theme.backgroundColor
        appViewController.applyTheme(theme)

        viewControllers?
            .compactMap { $0 as? NativeTabBackdropViewController }
            .forEach { $0.applyTheme(theme) }

        backdropGradientLayer.colors = theme.backdropGradientColors
        tabBar.overrideUserInterfaceStyle = theme == .neon ? .dark : .light
        tabBar.items?.forEach { item in
            item.setTitleTextAttributes([.foregroundColor: theme.unselectedColor], for: .normal)
            item.setTitleTextAttributes([.foregroundColor: theme.selectedColor], for: .selected)
        }
        tabBar.tintColor = theme.selectedColor
        tabBar.unselectedItemTintColor = theme.unselectedColor
        setNeedsStatusBarAppearanceUpdate()

        if persist {
            theme.store()
        }
    }

    private func select(_ tab: AppTab, notifyWebView: Bool) {
        guard viewControllers?.indices.contains(tab.rawValue) == true else {
            return
        }

        moveAppViewController(to: tab.rawValue)
        selectedIndex = tab.rawValue
        if notifyWebView {
            appViewController.selectWebTab(tab)
        }
    }

    private func moveAppViewController(to index: Int) {
        guard let container = viewControllers?[index],
              appViewController.parent !== container else {
            return
        }

        let appView = appViewController.view!
        let transitionSnapshot = appView.superview.flatMap { currentContainer -> UIView? in
            guard let snapshot = appView.snapshotView(afterScreenUpdates: false) else {
                return nil
            }

            snapshot.frame = appView.frame
            snapshot.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            currentContainer.insertSubview(snapshot, belowSubview: appView)
            return snapshot
        }

        if appViewController.parent != nil {
            appViewController.willMove(toParent: nil)
            appView.removeFromSuperview()
            appViewController.removeFromParent()
        }

        container.addChild(appViewController)
        appView.translatesAutoresizingMaskIntoConstraints = false
        container.view.addSubview(appView)
        NSLayoutConstraint.activate([
            appView.leadingAnchor.constraint(equalTo: container.view.leadingAnchor),
            appView.trailingAnchor.constraint(equalTo: container.view.trailingAnchor),
            appView.topAnchor.constraint(equalTo: container.view.topAnchor),
            appView.bottomAnchor.constraint(equalTo: container.view.bottomAnchor)
        ])
        appViewController.didMove(toParent: container)

        // Keep the previous frame visible until UITabBarController commits the
        // selected tab at the end of the current run-loop turn.
        DispatchQueue.main.async {
            transitionSnapshot?.removeFromSuperview()
        }
    }
}

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window?.backgroundColor = NativeTheme.stored.backgroundColor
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
