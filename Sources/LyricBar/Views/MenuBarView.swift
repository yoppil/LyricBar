//
//  MenuBarView.swift
//  LyricBar
//
//  Menu bar popover content view with in-popover navigation.
//

import SwiftUI
import KeyboardShortcuts

// MARK: - Navigation State
enum MenuBarScreen {
    case main
    case settings
    case searchLyrics
}

// MARK: - Root MenuBar View
struct MenuBarView: View {
    @State private var currentScreen: MenuBarScreen = .main
    
    var body: some View {
        Group {
            switch currentScreen {
            case .main:
                MainMenuView(currentScreen: $currentScreen)
            case .settings:
                EmbeddedSettingsView(currentScreen: $currentScreen)
            case .searchLyrics:
                EmbeddedSearchLyricsView(currentScreen: $currentScreen)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: currentScreen)
    }
}

// MARK: - Main Menu View
struct MainMenuView: View {
    @Binding var currentScreen: MenuBarScreen
    @ObservedObject private var playerController = PlayerController.shared
    @ObservedObject private var lyricsController = LyricsController.shared
    
    var body: some View {
        VStack(spacing: 12) {
            // Track Info
            TrackInfoSection()
            
            Divider()
            
            // Current Lyrics Display
            LyricsDisplaySection()
            
            Divider()
            
            // Playback Controls
            PlaybackControlsSection()
            
            Divider()
            
            // Quick Actions
            QuickActionsSection()
            
            Divider()
            
            // App Controls
            AppControlsSection(currentScreen: $currentScreen)
        }
        .padding()
        .frame(width: 320)
    }
}

// MARK: - Track Info Section
struct TrackInfoSection: View {
    @ObservedObject private var playerController = PlayerController.shared
    
    var body: some View {
        VStack(spacing: 4) {
            if let track = playerController.currentTrack {
                Text(track.title ?? "Unknown Title")
                    .font(.headline)
                    .lineLimit(1)
                
                Text(track.artist ?? "Unknown Artist")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                
                if let album = track.album {
                    Text(album)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            } else {
                Text("No Track Playing")
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Lyrics Display Section
struct LyricsDisplaySection: View {
    @ObservedObject private var lyricsController = LyricsController.shared
    
    var body: some View {
        VStack(spacing: 8) {
            if lyricsController.isSearching {
                ProgressView()
                    .scaleEffect(0.8)
                Text("Searching lyrics...")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else if let currentLine = lyricsController.currentLine {
                Text(currentLine)
                    .font(.system(size: 14, weight: .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(minHeight: 40)
                
                if let nextLine = lyricsController.nextLine {
                    Text(nextLine)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(1)
                }
            } else if lyricsController.currentLyrics != nil {
                Text("♪ ♪ ♪")
                    .font(.title2)
                    .foregroundColor(.secondary)
            } else {
                Text("No lyrics available")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 60)
    }
}

// MARK: - Playback Controls Section
struct PlaybackControlsSection: View {
    @ObservedObject private var playerController = PlayerController.shared
    
    var body: some View {
        HStack(spacing: 20) {
            Button(action: { playerController.skipToPreviousItem() }) {
                Image(systemName: "backward.fill")
                    .font(.title2)
            }
            .buttonStyle(.plain)
            
            Button(action: { playerController.playPause() }) {
                Image(systemName: playerController.playbackState == .playing ? "pause.fill" : "play.fill")
                    .font(.title)
            }
            .buttonStyle(.plain)
            
            Button(action: { playerController.skipToNextItem() }) {
                Image(systemName: "forward.fill")
                    .font(.title2)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Quick Actions Section
struct QuickActionsSection: View {
    @ObservedObject private var lyricsController = LyricsController.shared
    @AppStorage("desktopLyricsEnabled") private var desktopLyricsEnabled = true
    @AppStorage("showLyricsInMenuBar") private var showLyricsInMenuBar = true
    
    var body: some View {
        VStack(spacing: 8) {
            // Offset Controls
            HStack {
                Text("Offset: \(lyricsController.lyricsOffset)ms")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button("-") {
                    lyricsController.decreaseOffset()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                
                Button("+") {
                    lyricsController.increaseOffset()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            
            // Toggle Options
            Toggle("Desktop Lyrics", isOn: $desktopLyricsEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
            
            Toggle("Menu Bar Lyrics", isOn: $showLyricsInMenuBar)
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }
}

// MARK: - App Controls Section
struct AppControlsSection: View {
    @Binding var currentScreen: MenuBarScreen
    @ObservedObject private var playerController = PlayerController.shared
    
    var body: some View {
        VStack(spacing: 8) {
            // Player Selection
            Picker("Player", selection: $playerController.selectedPlayer) {
                ForEach(SupportedPlayer.allCases) { player in
                    Text(player.rawValue).tag(player)
                }
            }
            .pickerStyle(.menu)
            .controlSize(.small)
            
            HStack {
                Button("Search Lyrics") {
                    currentScreen = .searchLyrics
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                
                Spacer()
                
                Button("Settings") {
                    currentScreen = .settings
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }
}

// MARK: - Settings Tab
enum SettingsTab: String, CaseIterable {
    case general = "General"
    case appearance = "Appearance"
    case lyrics = "Lyrics"
    case shortcuts = "Shortcuts"
    
    var icon: String {
        switch self {
        case .general: return "gear"
        case .appearance: return "paintbrush"
        case .lyrics: return "text.quote"
        case .shortcuts: return "keyboard"
        }
    }
}

// MARK: - Embedded Settings View
struct EmbeddedSettingsView: View {
    @Binding var currentScreen: MenuBarScreen
    @State private var selectedTab: SettingsTab = .general
    @Namespace private var tabAnimation
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with back button
            HStack {
                Button(action: { currentScreen = .main }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
                
                Spacer()
                
                Text("Settings")
                    .font(.headline)
                
                Spacer()
                
                // Invisible spacer for centering
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("Back")
                }
                .opacity(0)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            
            // Modern Segmented Tab Bar with sliding animation
            HStack(spacing: 4) {
                ForEach(SettingsTab.allCases, id: \.self) { tab in
                    Button(action: { 
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedTab = tab 
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 11))
                            Text(tab.rawValue)
                                .font(.system(size: 12, weight: .medium))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .foregroundColor(selectedTab == tab ? .white : .secondary)
                        .background {
                            if selectedTab == tab {
                                Capsule()
                                    .fill(Color.accentColor)
                                    .matchedGeometryEffect(id: "activeTab", in: tabAnimation)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(
                Capsule()
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            
            Divider()
            
            // Content
            Group {
                switch selectedTab {
                case .general:
                    EmbeddedGeneralSettingsView()
                case .appearance:
                    EmbeddedAppearanceSettingsView()
                case .lyrics:
                    EmbeddedLyricsSettingsView()
                case .shortcuts:
                    EmbeddedShortcutsSettingsView()
                }
            }
            .frame(height: 300)
        }
        .frame(width: 400)
        .padding(.bottom, 8)
    }
}

// MARK: - Embedded General Settings
struct EmbeddedGeneralSettingsView: View {
    @ObservedObject private var playerController = PlayerController.shared
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("autoSearchLyrics") private var autoSearchLyrics = true
    @AppStorage("saveSearchedLyrics") private var saveSearchedLyrics = true
    
    var body: some View {
        Form {
            Section("Music Player") {
                Picker("Preferred Player", selection: $playerController.selectedPlayer) {
                    ForEach(SupportedPlayer.allCases) { player in
                        Text(player.rawValue).tag(player)
                    }
                }
                .pickerStyle(.menu)
            }
            
            Section("Launch") {
                Toggle("Launch at Login", isOn: $launchAtLogin)
            }
            
            Section("Lyrics") {
                Toggle("Auto-search lyrics", isOn: $autoSearchLyrics)
                Toggle("Save lyrics locally", isOn: $saveSearchedLyrics)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
}

// MARK: - Embedded Appearance Settings
struct EmbeddedAppearanceSettingsView: View {
    @AppStorage("desktopLyricsEnabled") private var desktopLyricsEnabled = true
    @AppStorage("showLyricsInMenuBar") private var showLyricsInMenuBar = true
    @AppStorage("desktopLyricsFontSize") private var desktopLyricsFontSize: Double = 28
    @AppStorage("desktopLyricsShadowEnabled") private var shadowEnabled = true
    @AppStorage("desktopLyricsBackgroundEnabled") private var backgroundEnabled = true
    @AppStorage("hideLyricsWhenPaused") private var hideLyricsWhenPaused = false
    
    var body: some View {
        Form {
            Section("Display") {
                Toggle("Desktop Lyrics", isOn: $desktopLyricsEnabled)
                Toggle("Menu Bar Lyrics", isOn: $showLyricsInMenuBar)
                Toggle("Hide when paused", isOn: $hideLyricsWhenPaused)
            }
            
            Section("Desktop Style") {
                HStack {
                    Text("Font Size")
                    Slider(value: $desktopLyricsFontSize, in: 16...48, step: 2)
                    Text("\(Int(desktopLyricsFontSize))pt")
                        .frame(width: 40)
                }
                Toggle("Shadow", isOn: $shadowEnabled)
                Toggle("Background", isOn: $backgroundEnabled)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
}

// MARK: - Embedded Lyrics Settings
struct EmbeddedLyricsSettingsView: View {
    @AppStorage("preferBilingualLyrics") private var preferBilingualLyrics = true
    @AppStorage("strictSearchEnabled") private var strictSearchEnabled = false
    
    var body: some View {
        Form {
            Section("Search") {
                Toggle("Strict Search", isOn: $strictSearchEnabled)
            }
            
            Section("Display") {
                Toggle("Prefer Bilingual", isOn: $preferBilingualLyrics)
            }
            
            Section("Storage") {
                Button("Open Lyrics Folder") {
                    openLyricsFolder()
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
    
    private func openLyricsFolder() {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let lyricsDir = applicationSupport.appendingPathComponent("LyricBar/Lyrics")
        
        if !FileManager.default.fileExists(atPath: lyricsDir.path) {
            try? FileManager.default.createDirectory(at: lyricsDir, withIntermediateDirectories: true)
        }
        
        NSWorkspace.shared.open(lyricsDir)
    }
}

// MARK: - Embedded Shortcuts Settings
struct EmbeddedShortcutsSettingsView: View {
    var body: some View {
        Form {
            Section("Keyboard Shortcuts") {
                KeyboardShortcuts.Recorder("Toggle Desktop", name: .toggleDesktopLyrics)
                KeyboardShortcuts.Recorder("Toggle Menu Bar", name: .toggleMenuBarLyrics)
                KeyboardShortcuts.Recorder("Offset +", name: .increaseOffset)
                KeyboardShortcuts.Recorder("Offset -", name: .decreaseOffset)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .onAppear {
            setupShortcutHandlers()
        }
    }
    
    private func setupShortcutHandlers() {
        KeyboardShortcuts.onKeyUp(for: .toggleDesktopLyrics) {
            let current = UserDefaults.standard.bool(forKey: "desktopLyricsEnabled")
            UserDefaults.standard.set(!current, forKey: "desktopLyricsEnabled")
        }
        
        KeyboardShortcuts.onKeyUp(for: .toggleMenuBarLyrics) {
            let current = UserDefaults.standard.bool(forKey: "showLyricsInMenuBar")
            UserDefaults.standard.set(!current, forKey: "showLyricsInMenuBar")
        }
        
        KeyboardShortcuts.onKeyUp(for: .increaseOffset) {
            Task { @MainActor in
                LyricsController.shared.increaseOffset()
            }
        }
        
        KeyboardShortcuts.onKeyUp(for: .decreaseOffset) {
            Task { @MainActor in
                LyricsController.shared.decreaseOffset()
            }
        }
    }
}

// MARK: - Embedded Search Lyrics View
struct EmbeddedSearchLyricsView: View {
    @Binding var currentScreen: MenuBarScreen
    @ObservedObject private var lyricsController = LyricsController.shared
    @ObservedObject private var playerController = PlayerController.shared
    
    @State private var searchTitle = ""
    @State private var searchArtist = ""
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with back button
            HStack {
                Button(action: { currentScreen = .main }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
                
                Spacer()
                
                Text("Search Lyrics")
                    .font(.headline)
                
                Spacer()
                
                // Invisible spacer for centering
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("Back")
                }
                .opacity(0)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            
            Divider()
            
            // Search Form
            VStack(spacing: 16) {
                TextField("Title", text: $searchTitle)
                    .textFieldStyle(.roundedBorder)
                
                TextField("Artist", text: $searchArtist)
                    .textFieldStyle(.roundedBorder)
                
                HStack {
                    Spacer()
                    
                    Button("Search") {
                        Task {
                            await lyricsController.searchLyrics(
                                title: searchTitle,
                                artist: searchArtist,
                                duration: playerController.currentTrack?.duration ?? 0
                            )
                            currentScreen = .main
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(searchTitle.isEmpty)
                }
            }
            .padding()
        }
        .frame(width: 320)
        .onAppear {
            if let track = playerController.currentTrack {
                searchTitle = track.title ?? ""
                searchArtist = track.artist ?? ""
            }
        }
    }
}

#Preview {
    MenuBarView()
}
