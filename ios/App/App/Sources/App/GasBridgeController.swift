import Foundation
import SwiftUI
import UIKit
import WebKit
import Capacitor

final class GasPageBridgeViewController: CAPBridgeViewController {
    let page: GasWebPage

    init(page: GasWebPage) {
        self.page = page
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        self.page = .gasPoints
        super.init(coder: coder)
    }

    override func instanceDescriptor() -> InstanceDescriptor {
        let descriptor = super.instanceDescriptor()
        descriptor.appStartPath = page.fileName
        descriptor.handleApplicationNotifications = (page == .gasPoints)
        return descriptor
    }
}

@MainActor
final class GasBridgeController: NSObject, ObservableObject {
    static let shared = GasBridgeController()

    @Published var selectedTab: GasAppTab = .gasPoints
    @Published var utilityPath: [GasWebPage] = []
    @Published var colorSchemeMode: AppColorSchemeMode
    @Published var liveSummary: LiveShiftSummary
    @Published var queueCount: Int = 0
    @Published var isOffline: Bool = false
    @Published var isSyncing: Bool = false
    @Published var toastMessage: String?
    @Published var toastSymbol: String = "checkmark.circle.fill"
    @Published var showAboutSheet: Bool = false

    weak var hostWindow: UIWindow?

    var activeWebView: WKWebView? {
        if let activePage = currentVisiblePage, let wv = bridgeControllers[activePage]?.webView {
            return wv
        }
        return bridgeControllers[.gasPoints]?.webView
    }

    private var currentVisiblePage: GasWebPage? {
        switch selectedTab {
        case .utilities:
            return utilityPath.last
        default:
            return selectedTab.webPage
        }
    }

    private let colorSchemeStorageKey = "gas_ios_color_scheme"
    private var bridgeControllers: [GasWebPage: GasPageBridgeViewController] = [:]
    private var configuredPages: Set<GasWebPage> = []
    private var registeredMessageHandlerPages: Set<GasWebPage> = []
    private var urlObservations: [GasWebPage: NSKeyValueObservation] = [:]
    private var pendingLocationWebViews: [UUID: WKWebView] = [:]
    private weak var messageHandler: WKScriptMessageHandler?
    private var currentTopInset: CGFloat = 116
    private var currentBottomInset: CGFloat = 96
    private var currentKeyboardHeight: CGFloat = 0
    private var latestClipboardHistoryJSON: String?
    private var toastDismissTask: Task<Void, Never>?

    private override init() {
        let savedSchemeRaw = UserDefaults.standard.string(forKey: colorSchemeStorageKey) ?? AppColorSchemeMode.system.rawValue
        self.colorSchemeMode = AppColorSchemeMode(rawValue: savedSchemeRaw) ?? .system
        self.liveSummary = LiveShiftSummary.loadFromSharedDefaults()
        super.init()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleKeyboardWillChangeFrame(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleKeyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    func configureMessageHandler(_ handler: WKScriptMessageHandler) {
        messageHandler = handler
        for page in Array(bridgeControllers.keys) {
            configureController(for: page)
        }
    }

    private func controller(for page: GasWebPage) -> GasPageBridgeViewController {
        if let existing = bridgeControllers[page] {
            configureController(for: page)
            return existing
        }
        let vc = GasPageBridgeViewController(page: page)
        bridgeControllers[page] = vc
        vc.loadViewIfNeeded()
        _ = vc.view
        configureController(for: page)
        return vc
    }

    private func configureController(for page: GasWebPage) {
        guard let vc = bridgeControllers[page] else { return }
        vc.loadViewIfNeeded()
        _ = vc.view

        guard let webView = vc.webView else { return }

        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        let userContentController = webView.configuration.userContentController
        if let messageHandler, !registeredMessageHandlerPages.contains(page) {
            registeredMessageHandlerPages.insert(page)
            userContentController.removeScriptMessageHandler(forName: "gasWidgetBridge")
            userContentController.removeScriptMessageHandler(forName: "gasLocationBridge")
            userContentController.removeScriptMessageHandler(forName: "gasShellBridge")
            userContentController.add(messageHandler, name: "gasWidgetBridge")
            userContentController.add(messageHandler, name: "gasLocationBridge")
            userContentController.add(messageHandler, name: "gasShellBridge")

            if page == .gasPoints && webView.url != nil {
                webView.evaluateJavaScript("if (typeof syncWidgetData === 'function') { syncWidgetData(); }", completionHandler: nil)
            }
        }

        if !configuredPages.contains(page) {
            configuredPages.insert(page)

            let startScript = WKUserScript(
                source: Self.documentStartScript(
                    themeValue: colorSchemeMode.jsThemeValue,
                    topInset: currentTopInset,
                    bottomInset: currentBottomInset
                ),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
            let endScript = WKUserScript(
                source: Self.documentEndScript(),
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
            userContentController.addUserScript(startScript)
            userContentController.addUserScript(endScript)

            urlObservations[page] = webView.observe(\.url, options: [.new]) { [weak self] _, change in
                let observedURL = change.newValue ?? nil
                Task { @MainActor [weak self] in
                    self?.handleObservedWebViewURL(observedURL, fromOwnerPage: page)
                }
            }

            applyThemeToWebView(webView)
            applySafeAreaInsetsToWebView(webView)
        }
    }

    func isWebViewAttached(to containerView: UIView, for page: GasWebPage) -> Bool {
        guard let vc = bridgeControllers[page] else { return false }
        let targetVC = containerView.nearestViewController()
        return vc.view.superview === containerView && vc.parent === targetVC
    }

    func attachWebView(to containerView: UIView, for page: GasWebPage) {
        let vc = controller(for: page)
        let targetVC = containerView.nearestViewController()
        let alreadyAttached = (vc.view.superview === containerView && vc.parent === targetVC)

        if vc.parent !== targetVC {
            if vc.parent != nil {
                vc.willMove(toParent: nil)
                vc.view.removeFromSuperview()
                vc.removeFromParent()
            }
            if let targetVC {
                targetVC.addChild(vc)
            }
        }

        if vc.view.superview !== containerView {
            vc.view.removeFromSuperview()
            vc.view.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview(vc.view)
            NSLayoutConstraint.activate([
                vc.view.topAnchor.constraint(equalTo: containerView.topAnchor),
                vc.view.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                vc.view.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
                vc.view.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
            ])
            if let targetVC, vc.parent === targetVC {
                vc.didMove(toParent: targetVC)
            }
        }

        if let webView = vc.webView {
            webView.isUserInteractionEnabled = true
            webView.scrollView.isScrollEnabled = true
            applySafeAreaInsetsToWebView(webView)
            if !alreadyAttached {
                applyThemeToWebView(webView)
            }
            if page == .clipboard && webView.url != nil {
                refreshClipboardTab(webView)
            }
        }
    }

    func updateSafeAreaInsets(top: CGFloat, bottom: CGFloat) {
        let windowTop = hostWindow?.safeAreaInsets.top ?? 0
        let minTop: CGFloat = (windowTop >= 44) ? max(windowTop + 52, 106) : max(windowTop + 44, 68)
        let effectiveTop = max(top, minTop)
        let effectiveBottom = max(bottom, 88)
        guard abs(effectiveTop - currentTopInset) > 0.5 || abs(effectiveBottom - currentBottomInset) > 0.5 else {
            return
        }
        currentTopInset = effectiveTop
        currentBottomInset = effectiveBottom
        for vc in bridgeControllers.values {
            if let webView = vc.webView {
                applySafeAreaInsetsToWebView(webView)
            }
        }
    }

    func syncWidgetFromGasPoints() {
        guard let webView = bridgeControllers[.gasPoints]?.webView, webView.url != nil else { return }
        webView.evaluateJavaScript("if (typeof syncWidgetData === 'function') { syncWidgetData(); }", completionHandler: nil)
    }

    func dismissKeyboardForTabSwitch() {
        hostWindow?.endEditing(true)
        let activePage = currentVisiblePage
        for (page, vc) in bridgeControllers where page != activePage {
            vc.view.endEditing(true)
            if let webView = vc.webView, webView.url != nil {
                webView.evaluateJavaScript(
                    "if (document.activeElement && typeof document.activeElement.blur === 'function') { document.activeElement.blur(); }",
                    completionHandler: nil
                )
            }
        }
        updateKeyboardHeight(0)
    }

    @objc nonisolated private func handleKeyboardWillChangeFrame(_ notification: Notification) {
        guard let endFrame = (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else {
            return
        }
        Task { @MainActor [weak self] in
            self?.applyKeyboardEndFrame(endFrame)
        }
    }

    @objc nonisolated private func handleKeyboardWillHide(_ notification: Notification) {
        Task { @MainActor [weak self] in
            self?.updateKeyboardHeight(0)
        }
    }

    private func applyKeyboardEndFrame(_ endFrame: CGRect) {
        let overlap: CGFloat
        if let window = hostWindow {
            let localFrame = window.convert(endFrame, from: nil)
            let intersection = window.bounds.intersection(localFrame)
            overlap = intersection.isNull ? 0 : max(0, window.bounds.maxY - intersection.minY)
        } else {
            overlap = max(0, UIScreen.main.bounds.height - endFrame.minY)
        }
        updateKeyboardHeight(overlap)
    }

    private func updateKeyboardHeight(_ height: CGFloat) {
        let rounded = height > 20 ? Int(height.rounded()) : 0
        guard abs(CGFloat(rounded) - currentKeyboardHeight) >= 1 else {
            return
        }
        currentKeyboardHeight = CGFloat(rounded)
        if rounded == 0 {
            for vc in bridgeControllers.values {
                if let webView = vc.webView, webView.url != nil {
                    applyKeyboardHeightToWebView(webView, height: 0)
                }
            }
        } else if let webView = activeWebView {
            applyKeyboardHeightToWebView(webView, height: rounded)
        }
    }

    private func applyKeyboardHeightToWebView(_ webView: WKWebView, height: Int) {
        let isOpen = height > 40 ? "true" : "false"
        let js = """
        (function() {
            var root = document.documentElement;
            if (!root) return;
            root.style.setProperty('--ios-keyboard-height', '\(height)px');
            root.classList.toggle('ios-keyboard-open', \(isOpen));
            window.__iosNativeKeyboardHeight = \(height);
            window.dispatchEvent(new CustomEvent('ios-keyboard-change', { detail: { height: \(height), open: \(isOpen) } }));
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func sanitizeInteractionState() {
        for vc in bridgeControllers.values {
            guard let webView = vc.webView else { continue }
            webView.isUserInteractionEnabled = true
            webView.scrollView.isScrollEnabled = true
        }
        guard let webView = activeWebView else { return }
        let js = """
        (function() {
            var sidebar = document.getElementById('sidebar');
            var overlay = document.getElementById('sidebar-overlay');
            if (sidebar) sidebar.classList.remove('open', 'swiping');
            if (overlay) overlay.classList.remove('active', 'swiping');
            var hasOpenModal = !!document.querySelector('.modal.open, .modal.active, .modal.show, .modal[style*="display: flex"], .modal[style*="display: block"]');
            if (!hasOpenModal && document.body) {
                document.body.classList.remove('no-scroll');
                if (document.body.style.overflow === 'hidden') {
                    document.body.style.overflow = '';
                }
            }
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func applyColorScheme(_ mode: AppColorSchemeMode) {
        colorSchemeMode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: colorSchemeStorageKey)
        hostWindow?.overrideUserInterfaceStyle = mode.uiStyle
        for vc in bridgeControllers.values {
            if let webView = vc.webView {
                applyThemeToWebView(webView)
            }
        }
    }

    func openGasPointsAndRun(jsCode: String, retries: Int = 12) {
        selectedTab = .gasPoints
        if !utilityPath.isEmpty {
            utilityPath.removeAll()
        }
        _ = controller(for: .gasPoints)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            self?.runJSWhenReady(jsCode, targetPage: .gasPoints, retries: retries)
        }
    }

    func openUtilityPage(_ page: GasWebPage) {
        selectedTab = .utilities
        utilityPath = [page]
    }

    func navigateToTabOrUtility(for page: GasWebPage) {
        switch page.owningTab {
        case .utilities:
            openUtilityPage(page)
        default:
            selectedTab = page.owningTab
            if !utilityPath.isEmpty {
                utilityPath.removeAll()
            }
        }
    }

    func triggerPrimaryAction(for tab: GasAppTab, utilityPage: GasWebPage? = nil) {
        let targetPage = utilityPage ?? tab.webPage
        guard let targetPage else { return }

        switch targetPage {
        case .gasPoints:
            runJSWhenReady("""
            (function() {
                if (typeof window.quickActionAddPoint === 'function') {
                    window.quickActionAddPoint();
                    return true;
                }
                return false;
            })();
            """, targetPage: targetPage)
        case .moneyCount:
            runJSWhenReady("""
            (function() {
                if (typeof saveCount === 'function') {
                    saveCount();
                    return true;
                }
                return false;
            })();
            """, targetPage: targetPage)
        case .locations:
            triggerRefresh(for: .locations)
        case .clipboard:
            runJSWhenReady("""
            (function() {
                if (typeof window.openMergeModal === 'function') {
                    window.openMergeModal();
                    return true;
                }
                return false;
            })();
            """, targetPage: targetPage)
        case .salary:
            runJSWhenReady("""
            (function() {
                if (typeof copySalaryToClipboard === 'function') {
                    copySalaryToClipboard();
                    return true;
                }
                return false;
            })();
            """, targetPage: targetPage)
        case .gasRemaining:
            runJSWhenReady("""
            (function() {
                if (typeof tinhTienGas === 'function') {
                    tinhTienGas();
                    return true;
                }
                return false;
            })();
            """, targetPage: targetPage)
        case .prediction:
            runJSWhenReady("""
            (function() {
                if (typeof buildReport === 'function') {
                    buildReport();
                    return true;
                }
                return false;
            })();
            """, targetPage: targetPage)
        }
    }

    func triggerRefresh(for page: GasWebPage) {
        let js: String
        switch page {
        case .gasPoints, .locations, .salary:
            js = """
            (function() {
                if (typeof taiDuLieu === 'function') { taiDuLieu(); return true; }
                location.reload();
                return true;
            })();
            """
        case .moneyCount:
            js = """
            (function() {
                if (typeof loadShiftsAndRevenue === 'function') { loadShiftsAndRevenue(); return true; }
                location.reload();
                return true;
            })();
            """
        case .clipboard:
            js = """
            (function() {
                if (typeof loadHistory === 'function') { loadHistory(); return true; }
                location.reload();
                return true;
            })();
            """
        case .gasRemaining:
            js = """
            (function() {
                if (typeof tinhTienGas === 'function') { tinhTienGas(); return true; }
                location.reload();
                return true;
            })();
            """
        case .prediction:
            js = """
            (function() {
                if (typeof loadData === 'function') { loadData(); return true; }
                location.reload();
                return true;
            })();
            """
        }
        evaluateJS(js, on: page)
    }

    func registerLocationRequester(_ webView: WKWebView?) -> UUID {
        let id = UUID()
        if let webView {
            pendingLocationWebViews[id] = webView
        }
        return id
    }

    func resolveLocationRequester(_ id: UUID) -> WKWebView? {
        pendingLocationWebViews.removeValue(forKey: id) ?? activeWebView
    }

    func evaluateJS(_ js: String, on page: GasWebPage? = nil, completion: ((Any?, Error?) -> Void)? = nil) {
        let targetWebView: WKWebView?
        if let page {
            targetWebView = controller(for: page).webView
        } else {
            targetWebView = activeWebView
        }
        guard let targetWebView else {
            completion?(nil, nil)
            return
        }
        targetWebView.evaluateJavaScript(js, completionHandler: completion)
    }

    func updateLiveSummary(from dict: [String: Any]) {
        let shift = dict["shift"] as? String ?? liveSummary.shiftName
        let count = (dict["count"] as? NSNumber)?.intValue ?? (dict["count"] as? Int) ?? liveSummary.count
        let totalFormatted = dict["totalFormatted"] as? String ?? liveSummary.totalFormatted
        let daNop = (dict["daNop"] as? NSNumber)?.intValue ?? (dict["daNop"] as? Int) ?? liveSummary.daNop
        let chuaNop = (dict["chuaNop"] as? NSNumber)?.intValue ?? (dict["chuaNop"] as? Int) ?? liveSummary.chuaNop
        let expenseFormatted = dict["expenseFormatted"] as? String ?? liveSummary.expenseFormatted
        let updatedAt = dict["updatedAt"] as? String ?? liveSummary.updatedAt

        liveSummary = LiveShiftSummary(
            shiftName: shift,
            count: count,
            totalFormatted: totalFormatted,
            daNop: daNop,
            chuaNop: chuaNop,
            expenseFormatted: expenseFormatted,
            updatedAt: updatedAt
        )
    }

    func handleShellMessage(_ dict: [String: Any]) {
        guard let type = dict["type"] as? String else { return }
        if type == "queueState" {
            let count = (dict["count"] as? NSNumber)?.intValue ?? (dict["count"] as? Int) ?? 0
            let offline = dict["offline"] as? Bool ?? false
            let syncing = dict["syncing"] as? Bool ?? false
            queueCount = count
            isOffline = offline
            isSyncing = syncing
        } else if type == "themeChanged" {
            if let theme = dict["theme"] as? String {
                if theme == "light" && colorSchemeMode != .light {
                    colorSchemeMode = .light
                    hostWindow?.overrideUserInterfaceStyle = .light
                } else if theme == "dark" && colorSchemeMode != .dark {
                    colorSchemeMode = .dark
                    hostWindow?.overrideUserInterfaceStyle = .dark
                }
            } else if colorSchemeMode != .system {
                colorSchemeMode = .system
                hostWindow?.overrideUserInterfaceStyle = .unspecified
            }
        } else if type == "clipboardUpdated" {
            let historyJson = dict["historyJson"] as? String
            let source = dict["source"] as? String ?? ""
            if let historyJson {
                latestClipboardHistoryJSON = historyJson
                syncClipboardJSON(historyJson, excludingSource: source)
            }
        }
    }

    private func jsonStringLiteral(_ value: String) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let arrStr = String(data: data, encoding: .utf8),
              arrStr.count >= 2 else {
            return nil
        }
        return String(arrStr.dropFirst().dropLast())
    }

    private func syncClipboardJSON(_ historyJson: String, excludingSource source: String) {
        guard let escapedLiteral = jsonStringLiteral(historyJson) else { return }

        if source != "clipboard", let clipWebView = bridgeControllers[.clipboard]?.webView, clipWebView.url != nil {
            let js = """
            (function() {
                try {
                    localStorage.setItem('clipboard_history', \(escapedLiteral));
                    if (typeof window.loadHistory === 'function' && !document.querySelector('#merge-modal.active')) {
                        window.loadHistory();
                    }
                } catch (e) {}
            })();
            """
            clipWebView.evaluateJavaScript(js, completionHandler: nil)
        }

        if source != "gasPoints", let gasWebView = bridgeControllers[.gasPoints]?.webView, gasWebView.url != nil {
            let js = """
            (function() {
                try {
                    localStorage.setItem('clipboard_history', \(escapedLiteral));
                } catch (e) {}
            })();
            """
            gasWebView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func refreshClipboardTab(_ webView: WKWebView) {
        if let historyJson = latestClipboardHistoryJSON, let escapedLiteral = jsonStringLiteral(historyJson) {
            let js = """
            (function() {
                try {
                    localStorage.setItem('clipboard_history', \(escapedLiteral));
                    if (typeof window.loadHistory === 'function' && !document.querySelector('#merge-modal.active')) {
                        window.loadHistory();
                    }
                } catch (e) {}
            })();
            """
            webView.evaluateJavaScript(js, completionHandler: nil)
        } else {
            let js = """
            (function() {
                if (typeof window.loadHistory === 'function' && !document.querySelector('#merge-modal.active')) {
                    window.loadHistory();
                }
            })();
            """
            webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    func showNativeToast(_ message: String, symbol: String = "checkmark.circle.fill") {
        toastDismissTask?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            toastMessage = message
            toastSymbol = symbol
        }
        toastDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.toastMessage = nil
            }
        }
    }

    // MARK: - Private Helpers

    private func handleObservedWebViewURL(_ url: URL?, fromOwnerPage ownerPage: GasWebPage) {
        guard let url else { return }
        let file = url.lastPathComponent

        if let matchedPage = GasWebPage.from(fileName: file), matchedPage != ownerPage {
            navigateToTabOrUtility(for: matchedPage)

            // Restore the original page inside ownerPage's dedicated WebView so its slot stays clean
            if let ownerWebView = bridgeControllers[ownerPage]?.webView {
                var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
                components?.path = (url.deletingLastPathComponent().path as NSString).appendingPathComponent(ownerPage.fileName)
                components?.query = nil
                components?.fragment = nil
                if let restoreURL = components?.url {
                    ownerWebView.load(URLRequest(url: restoreURL))
                }
            }
            return
        }

        if let ownerWebView = bridgeControllers[ownerPage]?.webView {
            applySafeAreaInsetsToWebView(ownerWebView)
            applyThemeToWebView(ownerWebView)
        }
    }

    private func runJSWhenReady(_ jsCode: String, targetPage: GasWebPage, retries: Int = 12) {
        let vc = controller(for: targetPage)
        guard let webView = vc.webView else {
            if retries > 0 {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    self?.runJSWhenReady(jsCode, targetPage: targetPage, retries: retries - 1)
                }
            }
            return
        }

        let currentFile = webView.url?.lastPathComponent.lowercased() ?? ""
        if currentFile != targetPage.fileName.lowercased() {
            if retries > 0 {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    self?.runJSWhenReady(jsCode, targetPage: targetPage, retries: retries - 1)
                }
            }
            return
        }

        webView.evaluateJavaScript(jsCode) { [weak self] result, _ in
            let ok = (result as? Bool) == true
            if !ok && retries > 0 {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    self?.runJSWhenReady(jsCode, targetPage: targetPage, retries: retries - 1)
                }
            }
        }
    }

    private func applySafeAreaInsetsToWebView(_ webView: WKWebView) {
        let top = Int(currentTopInset.rounded())
        let bottom = Int(currentBottomInset.rounded())
        let js = """
        (function() {
            var root = document.documentElement;
            if (!root) return;
            root.classList.add('ios-native-shell');
            root.style.setProperty('--ios-top-inset', '\(top)px');
            root.style.setProperty('--ios-bottom-inset', '\(bottom)px');
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    private func applyThemeToWebView(_ webView: WKWebView) {
        let jsTheme: String
        if let val = colorSchemeMode.jsThemeValue {
            jsTheme = """
            localStorage.setItem('gas_theme', '\(val)');
            document.documentElement.setAttribute('data-theme', '\(val)');
            """
        } else {
            jsTheme = """
            localStorage.removeItem('gas_theme');
            document.documentElement.removeAttribute('data-theme');
            """
        }

        let js = """
        (function() {
            var root = document.documentElement;
            if (root) root.classList.add('ios-native-shell');
            \(jsTheme)
            if (typeof applySavedTheme === 'function') { applySavedTheme(); }
            if (typeof updateThemeUI === 'function') { updateThemeUI(); }
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    private static func documentStartScript(themeValue: String?, topInset: CGFloat, bottomInset: CGFloat) -> String {
        let themeSnippet: String
        if let themeValue {
            themeSnippet = """
            try {
                localStorage.setItem('gas_theme', '\(themeValue)');
                document.documentElement.setAttribute('data-theme', '\(themeValue)');
            } catch (e) {}
            """
        } else {
            themeSnippet = """
            try {
                localStorage.removeItem('gas_theme');
                document.documentElement.removeAttribute('data-theme');
            } catch (e) {}
            """
        }

        return """
        (function() {
            var root = document.documentElement;
            if (root) {
                root.classList.add('ios-native-shell');
                root.style.setProperty('--ios-top-inset', '\(Int(topInset.rounded()))px');
                root.style.setProperty('--ios-bottom-inset', '\(Int(bottomInset.rounded()))px');
                root.style.setProperty('--ios-keyboard-height', '0px');
            }
            window.__iosNativeKeyboardHeight = 0;
            \(themeSnippet)
        })();
        """
    }

    private static func documentEndScript() -> String {
        return """
        (function() {
            function reportQueueState() {
                try {
                    var btn = document.getElementById('queueBtn');
                    if (!btn || !window.webkit || !window.webkit.messageHandlers || !window.webkit.messageHandlers.gasShellBridge) return;
                    var badge = document.getElementById('queue-badge') || document.getElementById('sidebar-queue-badge');
                    var count = badge ? (parseInt(badge.textContent || '0', 10) || 0) : 0;
                    window.webkit.messageHandlers.gasShellBridge.postMessage({
                        type: 'queueState',
                        count: count,
                        offline: btn.classList.contains('offline'),
                        syncing: btn.classList.contains('syncing')
                    });
                } catch (e) {}
            }
            var qBtn = document.getElementById('queueBtn');
            if (qBtn && typeof MutationObserver !== 'undefined') {
                var obs = new MutationObserver(reportQueueState);
                obs.observe(qBtn, { attributes: true, childList: true, subtree: true });
                reportQueueState();
            }
        })();
        """
    }
}
