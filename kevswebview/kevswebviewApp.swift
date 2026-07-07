//
//  kevswebviewApp.swift
//  kevswebview
//
//  Created on macOS
//

import SwiftUI
import AppKit
import UserNotifications

@main
struct kevswebviewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .background(WindowAccessor(stateManager: WindowStateManager.shared))
                .environmentObject(WindowStateManager.shared)
        }
        .windowStyle(.titleBar)
        .defaultSize(
            width: WindowStateManager.shared.windowWidth,
            height: WindowStateManager.shared.windowHeight
        )
        .commands {
            AppCommands()
        }

        WindowGroup("Calendar", id: "calendar") {
            ContentView()
                .background(WindowAccessor(stateManager: WindowStateManager.calendar))
                .environmentObject(WindowStateManager.calendar)
        }
        .windowStyle(.titleBar)
        .defaultSize(
            width: WindowStateManager.calendar.windowWidth,
            height: WindowStateManager.calendar.windowHeight
        )

        Settings {
            SettingsView()
        }
    }
}

struct AppCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open Calendar") {
                openWindow(id: "calendar")
            }
            .keyboardShortcut("n", modifiers: .command)
        }

        CommandGroup(after: .appSettings) {
            Button("Always On Top") {
                // Toggles the focused window via its pinned state manager
                if let focused = NSApp.keyWindow {
                    if focused == WindowStateManager.shared.window {
                        WindowStateManager.shared.toggleAlwaysOnTop()
                    } else if focused == WindowStateManager.calendar.window {
                        WindowStateManager.calendar.toggleAlwaysOnTop()
                    }
                }
            }
            .keyboardShortcut("t", modifiers: [.command, .shift])
        }

        CommandMenu("View") {
            Button("Zoom In") {
                NotificationCenter.default.post(name: NSNotification.Name("ZoomIn"), object: nil)
            }
            .keyboardShortcut("+", modifiers: .command)

            Button("Zoom Out") {
                NotificationCenter.default.post(name: NSNotification.Name("ZoomOut"), object: nil)
            }
            .keyboardShortcut("-", modifiers: .command)

            Button("Reset Zoom") {
                NotificationCenter.default.post(name: NSNotification.Name("ResetZoom"), object: nil)
            }
            .keyboardShortcut("0", modifiers: .command)
        }
    }
}

// Helper view to access NSWindow
struct WindowAccessor: NSViewRepresentable {
    let stateManager: WindowStateManager

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                setupWindow(window)
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    if let window = view.window {
                        setupWindow(window)
                    }
                }
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private func setupWindow(_ window: NSWindow) {
        stateManager.window = window

        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isMovableByWindowBackground = true
        window.title = stateManager.windowTitle

        let frame = NSRect(
            x: stateManager.windowX,
            y: stateManager.windowY,
            width: stateManager.windowWidth,
            height: stateManager.windowHeight
        )
        window.setFrame(frame, display: true)

        if stateManager.isAlwaysOnTop {
            window.level = .floating
        } else {
            window.level = .normal
        }

        NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: window,
            queue: .main
        ) { _ in
            stateManager.saveWindowFrame(window.frame)
        }

        NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification,
            object: window,
            queue: .main
        ) { _ in
            stateManager.saveWindowFrame(window.frame)
        }
    }
}

// App Delegate to handle notifications
class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("Notification authorization error: \(error)")
            } else {
                print("Notification authorization granted: \(granted)")
            }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        NSApp.activate(ignoringOtherApps: true)
        completionHandler()
    }
}
