import Foundation
import SwiftUI
import UIKit
import WebKit
import Capacitor

@MainActor
final class GasBridgeController: NSObject, ObservableObject {
    static let shared = GasBridgeController()

    let bridgeVC = CAPBridgeViewController()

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

    private let colorSchemeStorageKey = "gas_ios_color_scheme"
    private var isBridgeConfigured = false
    private var hasInstalledScripts = false
    private var urlObservation: NSKeyValueObservation?
    private var currentTopInset: CGFloat = 102
    private var currentBottomInset: CGFloat = 92
    private var toastDismissTask: Task<Void, Never>?
    private var pendingNavigationFile: String?

    private override init() {
        let savedSchemeRaw = UserDefaults.standard.string(forKey: colorSchemeStorageKey) ?? AppColorSchemeMode.system.rawValue
        self.colorSchemeMode = AppColorSchemeMode(rawValue: savedSchemeRaw) ?? .system
        self.liveSummary = LiveShiftSummary.loadFromSharedDefaults()
        super.init()
    }

    func configureBridgeIfNeeded(messageHandler: WKScriptMessageHandler) {
        bridgeVC.loadViewIfNeeded()
        _ = bridgeVC.view

        guard let webView = bridgeVC.webView else { return }

        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        let controller = webView.configuration.userContentController
        controller.removeScriptMessageHandler(forName: "gasWidgetBridge")
        controller.removeScriptMessageHandler(forName: "gasLocationBridge")
        controller.removeScriptMessageHandler(forName: "gasShellBridge")
        controller.add(messageHandler, name: "gasWidgetBridge")
        controller.add(messageHandler, name: "gasLocationBridge")
        controller.add(messageHandler, name: "gasShellBridge")

        if !hasInstalledScripts {
            hasInstalledScripts = true

            let startScript = WKUserScript(
                source: Self.documentStartScript(themeValue: colorSchemeMode.jsThemeValue, topInset: currentTopInset, bottomInset: currentBottomInset),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
            let endScript = WKUserScript(
                source: Self.documentEndScript(),
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
            controller.addUserScript(startScript)
            controller.addUserScript(endScript)
        }

        if !isBridgeConfigured {
            isBridgeConfigured = true
            urlObservation = webView.observe(\.url, options: [.new]) { [weak self] _, change in
                let observedURL = change.newValue ?? nil
                Task { @MainActor [weak self] in
                    self?.handleObservedWebViewURL(observedURL)
                }
            }
        }

        applyThemeToWebView()
        applySafeAreaInsetsToWebView()
    }

    func attachWebView(to containerView: UIView, for page: GasWebPage) {
        bridgeVC.loadViewIfNeeded()
        _ = bridgeVC.view

        let targetVC = containerView.nearestViewController()
        if bridgeVC.parent !== targetVC {
            if bridgeVC.parent != nil {
                bridgeVC.willMove(toParent: nil)
                bridgeVC.view.removeFromSuperview()
                bridgeVC.removeFromParent()
            }
            if let targetVC {
                targetVC.addChild(bridgeVC)
            }
        }

        if bridgeVC.view.superview !== containerView {
            bridgeVC.view.removeFromSuperview()
            bridgeVC.view.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview(bridgeVC.view)
            NSLayoutConstraint.activate([
                bridgeVC.view.topAnchor.constraint(equalTo: containerView.topAnchor),
                bridgeVC.view.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                bridgeVC.view.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
                bridgeVC.view.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
            ])
            if let targetVC, bridgeVC.parent === targetVC {
                bridgeVC.didMove(toParent: targetVC)
            }
        }

        navigateWebViewIfNeeded(to: page)
        applySafeAreaInsetsToWebView()
        applyThemeToWebView()
    }

    func updateSafeAreaInsets(top: CGFloat, bottom: CGFloat) {
        let effectiveTop = max(top, 59)
        let effectiveBottom = max(bottom, 84)
        guard abs(effectiveTop - currentTopInset) > 0.5 || abs(effectiveBottom - currentBottomInset) > 0.5 else {
            return
        }
        currentTopInset = effectiveTop
        currentBottomInset = effectiveBottom
        applySafeAreaInsetsToWebView()
    }

    func applyColorScheme(_ mode: AppColorSchemeMode) {
        colorSchemeMode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: colorSchemeStorageKey)
        hostWindow?.overrideUserInterfaceStyle = mode.uiStyle
        applyThemeToWebView()
    }

    func openGasPointsAndRun(jsCode: String, retries: Int = 12) {
        selectedTab = .gasPoints
        if !utilityPath.isEmpty {
            utilityPath.removeAll()
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            self?.runJSWhenReady(jsCode, targetFile: GasWebPage.gasPoints.fileName, retries: retries)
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
            """, targetFile: targetPage.fileName)
        case .moneyCount:
            runJSWhenReady("""
            (function() {
                if (typeof saveCount === 'function') {
                    saveCount();
                    return true;
                }
                return false;
            })();
            """, targetFile: targetPage.fileName)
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
            """, targetFile: targetPage.fileName)
        case .salary:
            runJSWhenReady("""
            (function() {
                if (typeof copySalaryToClipboard === 'function') {
                    copySalaryToClipboard();
                    return true;
                }
                return false;
            })();
            """, targetFile: targetPage.fileName)
        case .gasRemaining:
            runJSWhenReady("""
            (function() {
                if (typeof tinhTienGas === 'function') {
                    tinhTienGas();
                    return true;
                }
                return false;
            })();
            """, targetFile: targetPage.fileName)
        case .prediction:
            runJSWhenReady("""
            (function() {
                if (typeof buildReport === 'function') {
                    buildReport();
                    return true;
                }
                return false;
            })();
            """, targetFile: targetPage.fileName)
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
        evaluateJS(js)
    }

    func evaluateJS(_ js: String, completion: ((Any?, Error?) -> Void)? = nil) {
        guard let webView = bridgeVC.webView else {
            completion?(nil, nil)
            return
        }
        webView.evaluateJavaScript(js, completionHandler: completion)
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

    private func navigateWebViewIfNeeded(to page: GasWebPage) {
        guard let webView = bridgeVC.webView else { return }
        let currentURL = webView.url
        let currentFile = currentURL?.lastPathComponent ?? ""

        // Cold start: let Capacitor finish loading initial index.html
        if currentURL == nil && page == .gasPoints {
            pendingNavigationFile = nil
            return
        }

        if currentFile.lowercased() == page.fileName.lowercased() {
            pendingNavigationFile = nil
            return
        }

        if pendingNavigationFile?.lowercased() == page.fileName.lowercased() {
            return
        }

        pendingNavigationFile = page.fileName

        if let currentURL {
            var components = URLComponents(url: currentURL, resolvingAgainstBaseURL: false)
            let basePath = (currentURL.deletingLastPathComponent().path as NSString).appendingPathComponent(page.fileName)
            components?.path = basePath
            components?.query = nil
            components?.fragment = nil
            if let targetURL = components?.url {
                webView.load(URLRequest(url: targetURL))
                return
            }
        }

        let escaped = page.fileName.replacingOccurrences(of: "'", with: "\\'")
        webView.evaluateJavaScript("window.location.href = '\(escaped)';", completionHandler: nil)
    }

    private func handleObservedWebViewURL(_ url: URL?) {
        guard let url else { return }
        let file = url.lastPathComponent
        pendingNavigationFile = nil

        if let matchedPage = GasWebPage.from(fileName: file) {
            switch matchedPage.owningTab {
            case .utilities:
                if selectedTab != .utilities {
                    selectedTab = .utilities
                }
                if utilityPath.last != matchedPage {
                    utilityPath = [matchedPage]
                }
            default:
                if selectedTab != matchedPage.owningTab {
                    selectedTab = matchedPage.owningTab
                }
            }
        }

        applySafeAreaInsetsToWebView()
        applyThemeToWebView()
    }

    private func runJSWhenReady(_ jsCode: String, targetFile: String, retries: Int = 12) {
        guard let webView = bridgeVC.webView else {
            if retries > 0 {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    self?.runJSWhenReady(jsCode, targetFile: targetFile, retries: retries - 1)
                }
            }
            return
        }

        let currentFile = webView.url?.lastPathComponent.lowercased() ?? ""
        if currentFile != targetFile.lowercased() {
            if retries > 0 {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    self?.runJSWhenReady(jsCode, targetFile: targetFile, retries: retries - 1)
                }
            }
            return
        }

        webView.evaluateJavaScript(jsCode) { [weak self] result, _ in
            let ok = (result as? Bool) == true
            if !ok && retries > 0 {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    self?.runJSWhenReady(jsCode, targetFile: targetFile, retries: retries - 1)
                }
            }
        }
    }

    private func applySafeAreaInsetsToWebView() {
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
        bridgeVC.webView?.evaluateJavaScript(js, completionHandler: nil)
    }

    private func applyThemeToWebView() {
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
        bridgeVC.webView?.evaluateJavaScript(js, completionHandler: nil)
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
            }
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
