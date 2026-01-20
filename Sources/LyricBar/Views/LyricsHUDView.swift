//
//  LyricsHUDView.swift
//  LyricBar
//
//  A floating HUD window for displaying full lyrics with navigation.
//

import SwiftUI
import AppKit

// MARK: - Lyrics HUD Window Controller
class LyricsHUDWindowController: NSWindowController {
    static var shared: LyricsHUDWindowController?
    
    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 500),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        
        window.title = "Lyrics"
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.center()
        
        super.init(window: window)
        
        let hostingView = NSHostingView(rootView: LyricsHUDView())
        window.contentView = hostingView
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    static func show() {
        if shared == nil {
            shared = LyricsHUDWindowController()
        }
        shared?.showWindow(nil)
        shared?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

// MARK: - Lyrics HUD View
struct LyricsHUDView: View {
    @ObservedObject private var lyricsController = LyricsController.shared
    @ObservedObject private var playerController = PlayerController.shared
    @State private var hoveredLineIndex: Int?
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with track info
            HUDHeaderView()
            
            Divider()
            
            // Lyrics scroll view
            if let lyrics = lyricsController.currentLyrics {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(Array(lyrics.lines.enumerated()), id: \.offset) { index, line in
                                LyricsLineView(
                                    line: line,
                                    isCurrentLine: index == lyricsController.currentLineIndex,
                                    isHovered: index == hoveredLineIndex,
                                    onTap: {
                                        jumpToLine(at: index, lyrics: lyrics)
                                    }
                                )
                                .id(index)
                                .onHover { isHovered in
                                    hoveredLineIndex = isHovered ? index : nil
                                }
                            }
                        }
                        .padding()
                    }
                    .onChange(of: lyricsController.currentLineIndex) { _, newIndex in
                        if let index = newIndex {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                proxy.scrollTo(index, anchor: .center)
                            }
                        }
                    }
                }
            } else {
                VStack(spacing: 16) {
                    Spacer()
                    
                    if lyricsController.isSearching {
                        ProgressView()
                        Text("Searching lyrics...")
                            .foregroundColor(.secondary)
                    } else {
                        Image(systemName: "text.quote")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)
                        Text("No lyrics available")
                            .foregroundColor(.secondary)
                        
                        if playerController.currentTrack != nil {
                            Button("Search Lyrics") {
                                if let track = playerController.currentTrack {
                                    Task {
                                        await lyricsController.searchLyrics(for: track)
                                    }
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    
                    Spacer()
                }
            }
            
            Divider()
            
            // Footer with controls
            HUDFooterView()
        }
        .frame(minWidth: 300, minHeight: 400)
    }
    
    private func jumpToLine(at index: Int, lyrics: Lyrics) {
        let line = lyrics.lines[index]
        let position = line.position - lyrics.adjustedTimeDelay - Double(lyricsController.lyricsOffset) / 1000.0
        
        // Note: Jumping to position requires player support
        // This is a placeholder for the actual seek functionality
        print("Jump to position: \(position)")
    }
}

// MARK: - HUD Header View
struct HUDHeaderView: View {
    @ObservedObject private var playerController = PlayerController.shared
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(playerController.currentTrack?.title ?? "No Track")
                    .font(.headline)
                    .lineLimit(1)
                
                Text(playerController.currentTrack?.artist ?? "")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            // Playback state indicator
            Image(systemName: playerController.playbackState == .playing ? "play.fill" : "pause.fill")
                .foregroundColor(.secondary)
        }
        .padding()
        .background(.ultraThinMaterial)
    }
}

// MARK: - HUD Footer View
struct HUDFooterView: View {
    @ObservedObject private var lyricsController = LyricsController.shared
    
    var body: some View {
        HStack {
            // Offset controls
            HStack(spacing: 8) {
                Text("Offset:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Button(action: { lyricsController.decreaseOffset() }) {
                    Image(systemName: "minus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                
                Text("\(lyricsController.lyricsOffset)ms")
                    .font(.caption.monospacedDigit())
                    .frame(width: 60)
                
                Button(action: { lyricsController.increaseOffset() }) {
                    Image(systemName: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            
            Spacer()
            
            // Actions
            Button(action: { lyricsController.clearLyrics() }) {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Clear lyrics")
        }
        .padding()
        .background(.ultraThinMaterial)
    }
}

// MARK: - Lyrics Line View
struct LyricsLineView: View {
    let line: LyricsLine
    let isCurrentLine: Bool
    let isHovered: Bool
    let onTap: () -> Void
    
    var body: some View {
        HStack {
            Text(line.content)
                .font(.system(size: isCurrentLine ? 16 : 14, weight: isCurrentLine ? .semibold : .regular))
                .foregroundColor(isCurrentLine ? .accentColor : (isHovered ? .primary : .secondary))
                .lineLimit(nil)
                .multilineTextAlignment(.leading)
            
            Spacer()
            
            // Time stamp
            Text(formatTime(line.position))
                .font(.caption.monospacedDigit())
                .foregroundColor(.secondary.opacity(0.6))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background {
            if isCurrentLine {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.accentColor.opacity(0.1))
            } else if isHovered {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.secondary.opacity(0.1))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .animation(.easeInOut(duration: 0.15), value: isCurrentLine)
        .animation(.easeInOut(duration: 0.1), value: isHovered)
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Preview
#Preview {
    LyricsHUDView()
        .frame(width: 400, height: 500)
}
