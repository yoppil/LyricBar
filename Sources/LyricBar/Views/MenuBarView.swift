//
//  MenuBarView.swift
//  LyricBar
//
//  Menu bar popover content view.
//

import SwiftUI

struct MenuBarView: View {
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
            AppControlsSection()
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
    @ObservedObject private var playerController = PlayerController.shared
    @State private var showingSearchSheet = false
    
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
                    showingSearchSheet = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                
                Spacer()
                
                Button("Settings") {
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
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
        .sheet(isPresented: $showingSearchSheet) {
            SearchLyricsView()
        }
    }
}

// MARK: - Search Lyrics View
struct SearchLyricsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var lyricsController = LyricsController.shared
    @ObservedObject private var playerController = PlayerController.shared
    
    @State private var searchTitle = ""
    @State private var searchArtist = ""
    
    var body: some View {
        VStack(spacing: 16) {
            Text("Search Lyrics")
                .font(.headline)
            
            TextField("Title", text: $searchTitle)
                .textFieldStyle(.roundedBorder)
            
            TextField("Artist", text: $searchArtist)
                .textFieldStyle(.roundedBorder)
            
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                
                Spacer()
                
                Button("Search") {
                    Task {
                        await lyricsController.searchLyrics(
                            title: searchTitle,
                            artist: searchArtist,
                            duration: playerController.currentTrack?.duration ?? 0
                        )
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(searchTitle.isEmpty)
            }
        }
        .padding()
        .frame(width: 300)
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
