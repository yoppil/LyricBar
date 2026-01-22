//
//  LyricBarApp.swift
//  LyricBar
//
//  A modern lyrics display app for macOS.
//

import SwiftUI
import AppKit

@main
struct LyricBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            SettingsView()
        }
        
        MenuBarExtra {
            MenuBarView()
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Menu Bar Label
struct MenuBarLabel: View {
    @ObservedObject private var controller = LyricsController.shared
    @ObservedObject private var playerController = PlayerController.shared
    @AppStorage("showLyricsInMenuBar") private var showLyricsInMenuBar = true
    
    var body: some View {
        if showLyricsInMenuBar, let lyrics = controller.currentLine, !lyrics.isEmpty {
            Text(lyrics)
                .lineLimit(1)
        } else if showLyricsInMenuBar, controller.showTrackInfo, let track = playerController.currentTrack {
            // 歌詞表示前は曲名・歌手名を表示
            Text("\(track.title ?? "Unknown") - \(track.artist ?? "Unknown")")
                .lineLimit(1)
        } else {
            Image(systemName: "music.note")
        }
    }
}

// MARK: - App Delegate
class AppDelegate: NSObject, NSApplicationDelegate {
    var desktopLyricsWindow: DesktopLyricsWindowController?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Initialize shared controllers
        _ = LyricsController.shared
        _ = PlayerController.shared
        
        // Show desktop lyrics if enabled
        if UserDefaults.standard.bool(forKey: "desktopLyricsEnabled") {
            showDesktopLyrics()
        }
        
        // Register for user defaults changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDesktopLyricsSettingChanged),
            name: UserDefaults.didChangeNotification,
            object: nil
        )
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        // Save any pending state
        LyricsController.shared.savePendingLyrics()
    }
    
    @objc private func handleDesktopLyricsSettingChanged() {
        let enabled = UserDefaults.standard.bool(forKey: "desktopLyricsEnabled")
        if enabled && desktopLyricsWindow == nil {
            showDesktopLyrics()
        } else if !enabled {
            hideDesktopLyrics()
        }
    }
    
    func showDesktopLyrics() {
        if desktopLyricsWindow == nil {
            desktopLyricsWindow = DesktopLyricsWindowController()
        }
        desktopLyricsWindow?.showWindow(nil)
    }
    
    func hideDesktopLyrics() {
        desktopLyricsWindow?.close()
        desktopLyricsWindow = nil
    }
}
