//
//  SettingsView.swift
//  LyricBar
//
//  Application settings view.
//

import SwiftUI
import KeyboardShortcuts

// MARK: - Keyboard Shortcut Names
extension KeyboardShortcuts.Name {
    static let toggleDesktopLyrics = Self("toggleDesktopLyrics")
    static let toggleMenuBarLyrics = Self("toggleMenuBarLyrics")
    static let increaseOffset = Self("increaseOffset")
    static let decreaseOffset = Self("decreaseOffset")
    static let searchLyrics = Self("searchLyrics")
}

// MARK: - Settings View
struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }
            
            AppearanceSettingsView()
                .tabItem {
                    Label("Appearance", systemImage: "paintbrush")
                }
            
            LyricsSettingsView()
                .tabItem {
                    Label("Lyrics", systemImage: "text.quote")
                }
            
            ShortcutsSettingsView()
                .tabItem {
                    Label("Shortcuts", systemImage: "keyboard")
                }
            
            AboutView()
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 500, height: 400)
    }
}

// MARK: - General Settings
struct GeneralSettingsView: View {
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
                Toggle("Auto-search lyrics when track changes", isOn: $autoSearchLyrics)
                Toggle("Save searched lyrics locally", isOn: $saveSearchedLyrics)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - Appearance Settings
struct AppearanceSettingsView: View {
    @AppStorage("desktopLyricsEnabled") private var desktopLyricsEnabled = true
    @AppStorage("showLyricsInMenuBar") private var showLyricsInMenuBar = true
    @AppStorage("desktopLyricsFontSize") private var desktopLyricsFontSize: Double = 28
    @AppStorage("desktopLyricsShadowEnabled") private var shadowEnabled = true
    @AppStorage("desktopLyricsBackgroundEnabled") private var backgroundEnabled = true
    @AppStorage("desktopLyricsOneLineMode") private var oneLineMode = false
    @AppStorage("desktopLyricsDraggable") private var draggable = false
    @AppStorage("hideLyricsWhenPaused") private var hideLyricsWhenPaused = false
    
    @State private var textColor: Color = .white
    
    var body: some View {
        Form {
            Section("Display Options") {
                Toggle("Desktop Lyrics", isOn: $desktopLyricsEnabled)
                Toggle("Menu Bar Lyrics", isOn: $showLyricsInMenuBar)
                Toggle("Hide lyrics when paused", isOn: $hideLyricsWhenPaused)
            }
            
            Section("Desktop Lyrics Style") {
                HStack {
                    Text("Font Size")
                    Slider(value: $desktopLyricsFontSize, in: 16...48, step: 2)
                    Text("\(Int(desktopLyricsFontSize))pt")
                        .frame(width: 40)
                }
                
                ColorPicker("Text Color", selection: $textColor)
                
                Toggle("Show Shadow", isOn: $shadowEnabled)
                Toggle("Show Background", isOn: $backgroundEnabled)
                Toggle("Single Line Mode", isOn: $oneLineMode)
                Toggle("Draggable", isOn: $draggable)
                    .help("When enabled, you can drag the desktop lyrics to reposition them")
            }
        }
        .formStyle(.grouped)
        .padding()
        .onChange(of: textColor) { _, newValue in
            saveTextColor(newValue)
        }
        .onAppear {
            loadTextColor()
        }
    }
    
    private func loadTextColor() {
        if let data = UserDefaults.standard.data(forKey: "desktopLyricsColor"),
           let nsColor = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data) {
            textColor = Color(nsColor)
        }
    }
    
    private func saveTextColor(_ color: Color) {
        let nsColor = NSColor(color)
        if let data = try? NSKeyedArchiver.archivedData(withRootObject: nsColor, requiringSecureCoding: false) {
            UserDefaults.standard.set(data, forKey: "desktopLyricsColor")
        }
    }
}

// MARK: - Lyrics Settings
struct LyricsSettingsView: View {
    @AppStorage("preferBilingualLyrics") private var preferBilingualLyrics = true
    @AppStorage("strictSearchEnabled") private var strictSearchEnabled = false
    @AppStorage("chineseConversionIndex") private var chineseConversionIndex = 0
    
    let chineseConversionOptions = [
        "None",
        "Simplified to Traditional",
        "Traditional to Simplified"
    ]
    
    var body: some View {
        Form {
            Section("Search Options") {
                Toggle("Strict Search", isOn: $strictSearchEnabled)
                    .help("Only show results that closely match the title and artist")
            }
            
            Section("Display Options") {
                Toggle("Prefer Bilingual Lyrics", isOn: $preferBilingualLyrics)
                    .help("Show translation when available")
                
                Picker("Chinese Conversion", selection: $chineseConversionIndex) {
                    ForEach(0..<chineseConversionOptions.count, id: \.self) { index in
                        Text(chineseConversionOptions[index]).tag(index)
                    }
                }
            }
            
            Section("Lyrics Storage") {
                HStack {
                    Text("Lyrics saved to:")
                    Spacer()
                    Button("Open Folder") {
                        openLyricsFolder()
                    }
                }
                
                Text("~/Library/Application Support/LyricBar/Lyrics")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
    
    private func openLyricsFolder() {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let lyricsDir = applicationSupport.appendingPathComponent("LyricBar/Lyrics")
        
        // Create directory if it doesn't exist
        if !FileManager.default.fileExists(atPath: lyricsDir.path) {
            try? FileManager.default.createDirectory(at: lyricsDir, withIntermediateDirectories: true)
        }
        
        NSWorkspace.shared.open(lyricsDir)
    }
}

// MARK: - Shortcuts Settings
struct ShortcutsSettingsView: View {
    var body: some View {
        Form {
            Section("Keyboard Shortcuts") {
                KeyboardShortcuts.Recorder("Toggle Desktop Lyrics", name: .toggleDesktopLyrics)
                KeyboardShortcuts.Recorder("Toggle Menu Bar Lyrics", name: .toggleMenuBarLyrics)
                KeyboardShortcuts.Recorder("Increase Offset", name: .increaseOffset)
                KeyboardShortcuts.Recorder("Decrease Offset", name: .decreaseOffset)
                KeyboardShortcuts.Recorder("Search Lyrics", name: .searchLyrics)
            }
        }
        .formStyle(.grouped)
        .padding()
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

// MARK: - About View
struct AboutView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "music.note.list")
                .font(.system(size: 64))
                .foregroundColor(.accentColor)
            
            Text("LyricBar")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("Version 1.0.0")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Text("A modern lyrics display app for macOS")
                .font(.body)
                .foregroundColor(.secondary)
            
            Divider()
                .frame(width: 200)
            
            VStack(spacing: 8) {
                Text("Inspired by LyricsX")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Link("GitHub Repository", destination: URL(string: "https://github.com/ddddxxx/LyricsX")!)
                    .font(.caption)
            }
            
            Spacer()
            
            Text("© 2024 LyricBar")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Preview
#Preview {
    SettingsView()
}
