//
//  WindowStateManager.swift
//  kevswebview
//
//  Manages window state persistence and always-on-top functionality
//

import SwiftUI
import AppKit
import Combine

class WindowStateManager: ObservableObject {
    static let shared = WindowStateManager(id: "tasks", defaultURLFallback: "https://calendar.google.com/calendar/u/0/r/tasks")
    static let calendar = WindowStateManager(id: "calendar", defaultURLFallback: "https://calendar.google.com")

    let id: String
    weak var window: NSWindow?
    private let userDefaults = UserDefaults.standard

    @Published var windowX: Double {
        didSet { userDefaults.set(windowX, forKey: key("windowX")) }
    }
    @Published var windowY: Double {
        didSet { userDefaults.set(windowY, forKey: key("windowY")) }
    }
    @Published var windowWidth: Double {
        didSet { userDefaults.set(windowWidth, forKey: key("windowWidth")) }
    }
    @Published var windowHeight: Double {
        didSet { userDefaults.set(windowHeight, forKey: key("windowHeight")) }
    }
    @Published var isAlwaysOnTop: Bool {
        didSet {
            userDefaults.set(isAlwaysOnTop, forKey: key("isAlwaysOnTop"))
            updateWindowLevel()
        }
    }
    @Published var defaultURL: String {
        didSet { userDefaults.set(defaultURL, forKey: key("defaultURL")) }
    }

    var windowTitle: String {
        id == "tasks" ? "Kevs — Tasks" : "Kevs — Calendar"
    }

    private func key(_ k: String) -> String { "\(id)_\(k)" }

    init(id: String, defaultURLFallback: String) {
        self.id = id

        let savedX = userDefaults.double(forKey: "\(id)_windowX")
        let savedY = userDefaults.double(forKey: "\(id)_windowY")
        let savedWidth = userDefaults.double(forKey: "\(id)_windowWidth")
        let savedHeight = userDefaults.double(forKey: "\(id)_windowHeight")
        let savedAlwaysOnTop = userDefaults.bool(forKey: "\(id)_isAlwaysOnTop")

        // Migrate tasks window from old unprefixed keys
        let savedURL: String
        if let url = userDefaults.string(forKey: "\(id)_defaultURL") {
            savedURL = url
        } else if id == "tasks", let url = userDefaults.string(forKey: "defaultURL") {
            savedURL = url
        } else {
            savedURL = defaultURLFallback
        }

        self.windowX = savedX == 0 ? 100 : savedX
        self.windowY = savedY == 0 ? 100 : savedY
        self.windowWidth = savedWidth == 0 ? 800 : savedWidth
        self.windowHeight = savedHeight == 0 ? 600 : savedHeight
        self.isAlwaysOnTop = savedAlwaysOnTop
        self.defaultURL = savedURL
    }

    func saveWindowFrame(_ frame: NSRect) {
        windowX = frame.origin.x
        windowY = frame.origin.y
        windowWidth = frame.width
        windowHeight = frame.height
    }

    func toggleAlwaysOnTop() {
        isAlwaysOnTop.toggle()
    }

    func updateWindowLevel() {
        DispatchQueue.main.async {
            self.window?.level = self.isAlwaysOnTop ? .floating : .normal
        }
    }
}
