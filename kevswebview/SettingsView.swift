//
//  SettingsView.swift
//  kevswebview
//
//  Settings panel for URL configuration
//

import SwiftUI

struct SettingsView: View {
    @StateObject private var tasksManager = WindowStateManager.shared
    @StateObject private var calendarManager = WindowStateManager.calendar
    @State private var tasksURLString: String = ""
    @State private var calendarURLString: String = ""

    var body: some View {
        Form {
            Section("Tasks Window") {
                TextField("URL", text: $tasksURLString)
                    .textFieldStyle(.roundedBorder)
                    .onAppear { tasksURLString = tasksManager.defaultURL }
                    .onChange(of: tasksURLString) { _, newValue in
                        tasksManager.defaultURL = newValue
                    }

                Button("Load URL") {
                    if URL(string: tasksURLString) != nil {
                        tasksManager.defaultURL = tasksURLString
                        NotificationCenter.default.post(name: NSNotification.Name("ReloadWebView"), object: nil)
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            Section("Calendar Window") {
                TextField("URL", text: $calendarURLString)
                    .textFieldStyle(.roundedBorder)
                    .onAppear { calendarURLString = calendarManager.defaultURL }
                    .onChange(of: calendarURLString) { _, newValue in
                        calendarManager.defaultURL = newValue
                    }
            }

            Section("Window") {
                Toggle("Tasks Always On Top", isOn: Binding(
                    get: { tasksManager.isAlwaysOnTop },
                    set: { tasksManager.isAlwaysOnTop = $0; tasksManager.updateWindowLevel() }
                ))
                Toggle("Calendar Always On Top", isOn: Binding(
                    get: { calendarManager.isAlwaysOnTop },
                    set: { calendarManager.isAlwaysOnTop = $0; calendarManager.updateWindowLevel() }
                ))
                Text("Keyboard shortcut: ⌘⇧T (focused window)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("Presets") {
                Button("Google Tasks") {
                    tasksURLString = "https://calendar.google.com/calendar/u/0/r/tasks"
                    tasksManager.defaultURL = tasksURLString
                }
                .buttonStyle(.borderless)

                Button("Google Calendar") {
                    calendarURLString = "https://calendar.google.com"
                    calendarManager.defaultURL = calendarURLString
                }
                .buttonStyle(.borderless)
            }
        }
        .padding()
        .frame(width: 500, height: 450)
    }
}

#Preview {
    SettingsView()
}
