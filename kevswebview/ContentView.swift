//
//  ContentView.swift
//  kevswebview
//
//  Main content view with webview and navigation controls
//

import SwiftUI
import WebKit

struct ContentView: View {
    @EnvironmentObject var windowStateManager: WindowStateManager
    @Environment(\.openWindow) var openWindow
    @State private var isLoading = false
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var currentURL: URL = URL(string: "about:blank")!
    @State private var webView: WKWebView?
    @State private var hasInitialized = false
    @State private var hasOpenedSecondWindow = false
    @State private var zoomLevel: Double = 1.0

    var body: some View {
        VStack(spacing: 0) {
            // Navigation toolbar
            HStack {
                Button(action: goBack) {
                    Image(systemName: "chevron.left")
                }
                .disabled(!canGoBack)
                .buttonStyle(.borderless)

                Button(action: goForward) {
                    Image(systemName: "chevron.right")
                }
                .disabled(!canGoForward)
                .buttonStyle(.borderless)

                Button(action: reload) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)

                Spacer()

                // Zoom controls
                Button(action: zoomOut) {
                    Image(systemName: "minus.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Zoom Out (⌘-)")

                Text("\(Int(zoomLevel * 100))%")
                    .font(.system(size: 11))
                    .frame(width: 40)
                    .monospacedDigit()

                Button(action: zoomIn) {
                    Image(systemName: "plus.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Zoom In (⌘+)")

                Button(action: resetZoom) {
                    Image(systemName: "1.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Reset Zoom (⌘0)")

                if isLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(width: 16, height: 16)
                        .padding(.leading, 8)
                }

                Button(action: toggleAlwaysOnTop) {
                    Image(systemName: windowStateManager.isAlwaysOnTop ? "pin.fill" : "pin")
                }
                .buttonStyle(.borderless)
                .help("Always On Top (⌘⇧T)")
                .padding(.leading, 8)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(NSColor.controlBackgroundColor))

            // WebView
            WebView(
                url: currentURL,
                isLoading: $isLoading,
                canGoBack: $canGoBack,
                canGoForward: $canGoForward,
                onWebViewCreated: { webView in
                    self.webView = webView
                    // Apply saved zoom level when webview is created
                    if let savedZoom = UserDefaults.standard.object(forKey: "zoomLevel") as? Double {
                        self.zoomLevel = savedZoom
                        webView.pageZoom = savedZoom
                    }
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            if !hasInitialized {
                hasInitialized = true
                loadURL()
                // Tasks window opens the calendar window on first launch
                if !hasOpenedSecondWindow && windowStateManager.id == "tasks" {
                    hasOpenedSecondWindow = true
                    openWindow(id: "calendar")
                }
            }
        }
        .onChange(of: windowStateManager.defaultURL) { oldValue, newValue in
            if let url = URL(string: newValue), url.absoluteString != currentURL.absoluteString {
                currentURL = url
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ReloadWebView"))) { _ in
            let urlString = windowStateManager.defaultURL
            if let url = URL(string: urlString), url.absoluteString != currentURL.absoluteString {
                currentURL = url
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ZoomIn"))) { _ in
            zoomIn()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ZoomOut"))) { _ in
            zoomOut()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ResetZoom"))) { _ in
            resetZoom()
        }
    }

    private func loadURL() {
        let urlString = windowStateManager.defaultURL
        if let url = URL(string: urlString), url.absoluteString != currentURL.absoluteString {
            currentURL = url
        }
    }

    private func goBack() {
        webView?.goBack()
    }

    private func goForward() {
        webView?.goForward()
    }

    private func reload() {
        webView?.reload()
    }

    private func toggleAlwaysOnTop() {
        windowStateManager.toggleAlwaysOnTop()
    }

    private func zoomIn() {
        zoomLevel = min(zoomLevel + 0.1, 3.0)
        webView?.pageZoom = zoomLevel
        UserDefaults.standard.set(zoomLevel, forKey: "zoomLevel")
    }

    private func zoomOut() {
        zoomLevel = max(zoomLevel - 0.1, 0.5)
        webView?.pageZoom = zoomLevel
        UserDefaults.standard.set(zoomLevel, forKey: "zoomLevel")
    }

    private func resetZoom() {
        zoomLevel = 1.0
        webView?.pageZoom = zoomLevel
        UserDefaults.standard.set(zoomLevel, forKey: "zoomLevel")
    }
}

#Preview {
    ContentView()
        .environmentObject(WindowStateManager.shared)
}
