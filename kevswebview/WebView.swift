//
//  WebView.swift
//  kevswebview
//
//  WKWebView wrapper for SwiftUI
//

import SwiftUI
import WebKit
import UserNotifications
import AuthenticationServices
import AppKit

// Weak proxy to avoid retain cycle between WKUserContentController and Coordinator
private class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: WKScriptMessageHandler?
    init(_ delegate: WKScriptMessageHandler) { self.delegate = delegate }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

struct WebView: NSViewRepresentable {
    let url: URL
    @Binding var isLoading: Bool
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    var onWebViewCreated: ((WKWebView) -> Void)?

    // Optional: Configure OAuth detection and callback
    var oauthAuthorizeHost: String? = "accounts.google.com"
    var oauthAuthorizePathPrefix: String? = "/o/oauth2"
    var oauthCallbackScheme: String? = "kevswebview" // default callback scheme

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        let parent: WebView
        var webView: WKWebView?
        var lastRequestedURL: URL?

        private var authSession: ASWebAuthenticationSession?

        private func maybeStartOAuthSession(for url: URL, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) -> Bool {
            // Ensure configured and matches our detection rules
            guard let parent = webView?.navigationDelegate as? Coordinator ?? self as Coordinator?,
                  let host = url.host?.lowercased(),
                  let oauthHost = parent.parent.oauthAuthorizeHost?.lowercased(),
                  host == oauthHost,
                  let basePrefix = parent.parent.oauthAuthorizePathPrefix,
                  [basePrefix, basePrefix + "/v2"].contains(where: { url.path.hasPrefix($0) }),
                  let callbackScheme = parent.parent.oauthCallbackScheme, !callbackScheme.isEmpty else {
                return false
            }

            // Start ASWebAuthenticationSession
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: callbackScheme) { [weak self] callbackURL, error in
                // You may want to parse callbackURL for tokens or codes here
                if let callbackURL = callbackURL, let webView = self?.webView {
                    // Load the callback URL in the same webView to continue the flow
                    DispatchQueue.main.async {
                        webView.load(URLRequest(url: callbackURL))
                    }
                }
                // Release session
                self?.authSession = nil
            }
            session.prefersEphemeralWebBrowserSession = false
            self.authSession = session
            _ = session.start()

            // Cancel the original WKWebView navigation
            decisionHandler(.cancel)
            return true
        }

        init(_ parent: WebView) {
            self.parent = parent
            super.init()
        }

        /// True for google.com and any of its subdomains (accounts./calendar./etc.).
        static func isGoogleHost(_ host: String?) -> Bool {
            guard let host = host?.lowercased() else { return false }
            return host == "google.com" || host.hasSuffix(".google.com")
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async { self.parent.isLoading = true }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.canGoBack = webView.canGoBack
                self.parent.canGoForward = webView.canGoForward
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async { self.parent.isLoading = false }
            print("WebView navigation failed: \(error.localizedDescription)")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async { self.parent.isLoading = false }
            let nsError = error as NSError
            // Ignore cancellation errors (code -999)
            if nsError.domain != NSURLErrorDomain || nsError.code != NSURLErrorCancelled {
                print("WebView provisional navigation failed: \(error.localizedDescription)")
            }
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            // 0) For now: hand user-initiated link clicks off to Safari (the system
            // default browser) instead of handling them inside the WebView — EXCEPT
            // for google.com, which must stay in-app so the OAuth login can pass
            // back into the WebView. Programmatic/initial loads (navigationType !=
            // .linkActivated) always load in-app so the pages keep working.
            if navigationAction.navigationType == .linkActivated,
               (url.scheme == "http" || url.scheme == "https"),
               !Coordinator.isGoogleHost(url.host) {
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }

            // 1) OAuth handoff disabled by request. To re-enable, uncomment below.
            // if maybeStartOAuthSession(for: url, decisionHandler: decisionHandler) {
            //     return
            // }

            // 2) Otherwise, follow host allowlist policy
            let host = url.host?.lowercased()
            let isHTTP = (url.scheme == "http" || url.scheme == "https")
            let allowedHosts: Set<String> = ["accounts.google.com", "calendar.google.com"]
            let isAllowedHost = host.map { allowedHosts.contains($0) } ?? false

            // Popup interception disabled by request. To re-enable, uncomment below.
            // if navigationAction.targetFrame == nil {
            //     if isAllowedHost {
            //         webView.load(navigationAction.request)
            //         decisionHandler(.cancel)
            //         return
            //     }
            //     // For other hosts, let external handling occur below
            // }

            if isAllowedHost {
                // Keep accounts.google.com and calendar.google.com inside the app
                decisionHandler(.allow)
                return
            }

            // Allow other http/https links to load inside the WebView
            if isHTTP {
                decisionHandler(.allow)
                return
            }

            // Non-http(s) schemes: allow by default (or customize as needed)
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            // For now: send non-Google popup / new-window requests to Safari.
            // Google popups (e.g. the OAuth sign-in window) are loaded into the
            // existing WebView instead, so the login can pass back to the app.
            if let popupURL = navigationAction.request.url {
                if Coordinator.isGoogleHost(popupURL.host) {
                    webView.load(navigationAction.request)
                } else if popupURL.scheme == "http" || popupURL.scheme == "https" {
                    NSWorkspace.shared.open(popupURL)
                }
            }
            return nil
        }

        // Grant notification permission when the web page requests it (macOS 14+)
        @available(macOS 14.0, *)
        func webView(_ webView: WKWebView, requestNotificationPermissionFor origin: WKSecurityOrigin, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(.grant)
        }

        // Receive bridged Web Notifications from the JS override
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "notifications",
                  let body = message.body as? [String: Any],
                  let title = body["title"] as? String else { return }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body["body"] as? String ?? ""
            content.sound = .default

            let request = UNNotificationRequest(
                identifier: UUID().uuidString,
                content: content,
                trigger: nil
            )
            UNUserNotificationCenter.current().add(request)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()

        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = preferences
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false

        if #available(macOS 13.3, *) {
            configuration.preferences.isElementFullscreenEnabled = true
        }

        configuration.applicationNameForUserAgent = "Version/17.0 Safari/605.1.15"

        // Bridge Web Notifications to native UNUserNotifications
        let notificationScript = WKUserScript(
            source: """
            (function() {
                function NativeNotification(title, options) {
                    window.webkit.messageHandlers.notifications.postMessage({
                        title: String(title),
                        body: options && options.body ? String(options.body) : ''
                    });
                }
                NativeNotification.permission = 'granted';
                NativeNotification.requestPermission = function(cb) {
                    if (cb) cb('granted');
                    return Promise.resolve('granted');
                };
                window.Notification = NativeNotification;
            })();
            """,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        configuration.userContentController.addUserScript(notificationScript)
        configuration.userContentController.add(
            WeakScriptMessageHandler(context.coordinator),
            name: "notifications"
        )

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsMagnification = true
        context.coordinator.webView = webView

        // Present as a genuine, current desktop Safari. A Chrome UA coming from a
        // WebKit view is a mismatch that Google flags as an "insecure" embedded
        // browser ("This browser or app may not be secure"). A real Safari UA that
        // matches the underlying WebKit engine is far more likely to be accepted.
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4.1 Safari/605.1.15"

        context.coordinator.lastRequestedURL = url
        webView.load(URLRequest(url: url))

        DispatchQueue.main.async { self.onWebViewCreated?(webView) }

        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        // CRITICAL: Only load if the URL prop has actually changed from what we last requested
        // This prevents reload loops that would interrupt text input
        if context.coordinator.lastRequestedURL != url {
            context.coordinator.lastRequestedURL = url
            webView.load(URLRequest(url: url))
        }
    }
}

