//
//  DesktopLyricsView.swift
//  LyricBar
//
//  Desktop overlay lyrics view with karaoke-style display.
//

import SwiftUI
import AppKit

// MARK: - Desktop Lyrics Window Controller
class DesktopLyricsWindowController: NSWindowController {
    static let frameAutosaveName = NSWindow.FrameAutosaveName("DesktopLyricsWindow")
    
    init() {
        let window = DesktopLyricsWindow()
        super.init(window: window)
        
        let hostingView = NSHostingView(rootView: DesktopLyricsContentView())
        window.contentView = hostingView
        
        window.setFrameUsingName(Self.frameAutosaveName, force: true)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.orderFront(nil)
    }
}

// MARK: - Desktop Lyrics Window
class DesktopLyricsWindow: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 150),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        ignoresMouseEvents = !UserDefaults.standard.bool(forKey: "desktopLyricsDraggable")
        
        // Position at bottom center of main screen
        if let screen = NSScreen.main {
            let screenFrame = screen.visibleFrame
            let windowFrame = NSRect(
                x: screenFrame.midX - frame.width / 2,
                y: screenFrame.minY + 100,
                width: frame.width,
                height: frame.height
            )
            setFrame(windowFrame, display: true)
        }
        
        // Observe draggable setting
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDraggableSettingChanged),
            name: UserDefaults.didChangeNotification,
            object: nil
        )
    }
    
    @objc private func handleDraggableSettingChanged() {
        ignoresMouseEvents = !UserDefaults.standard.bool(forKey: "desktopLyricsDraggable")
    }
    
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    
    // Enable dragging
    override func mouseDragged(with event: NSEvent) {
        guard UserDefaults.standard.bool(forKey: "desktopLyricsDraggable") else { return }
        
        let currentLocation = frame.origin
        let newOrigin = NSPoint(
            x: currentLocation.x + event.deltaX,
            y: currentLocation.y - event.deltaY
        )
        setFrameOrigin(newOrigin)
        saveFrame(usingName: DesktopLyricsWindowController.frameAutosaveName)
    }
}

// MARK: - Desktop Lyrics Content View
struct DesktopLyricsContentView: View {
    @ObservedObject private var lyricsController = LyricsController.shared
    @ObservedObject private var playerController = PlayerController.shared
    
    @AppStorage("desktopLyricsEnabled") private var isEnabled = true
    @AppStorage("desktopLyricsFontSize") private var fontSize: Double = 28
    @AppStorage("desktopLyricsShadowEnabled") private var shadowEnabled = true
    @AppStorage("desktopLyricsBackgroundEnabled") private var backgroundEnabled = true
    @AppStorage("desktopLyricsOneLineMode") private var oneLineMode = false
    @AppStorage("hideLyricsWhenPaused") private var hideLyricsWhenPaused = false
    
    @State private var textColor: Color = .white
    
    var body: some View {
        if isEnabled && shouldShowLyrics {
            VStack(spacing: 8) {
                // Current line
                if let currentLine = lyricsController.currentLine {
                    Text(currentLine)
                        .font(.system(size: fontSize, weight: .bold, design: .rounded))
                        .foregroundColor(textColor)
                        .shadow(color: shadowEnabled ? .black.opacity(0.8) : .clear, radius: 2, x: 1, y: 1)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                
                // Next line (if not in one line mode)
                if !oneLineMode, let nextLine = lyricsController.nextLine {
                    Text(nextLine)
                        .font(.system(size: fontSize * 0.75, weight: .medium, design: .rounded))
                        .foregroundColor(textColor.opacity(0.7))
                        .shadow(color: shadowEnabled ? .black.opacity(0.5) : .clear, radius: 1, x: 1, y: 1)
                        .multilineTextAlignment(.center)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background {
                if backgroundEnabled {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.ultraThinMaterial)
                        .opacity(0.8)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: lyricsController.currentLine)
        }
    }
    
    private var shouldShowLyrics: Bool {
        if hideLyricsWhenPaused && playerController.playbackState != .playing {
            return false
        }
        return lyricsController.currentLine != nil
    }
}

// MARK: - Preview
#Preview {
    DesktopLyricsContentView()
        .frame(width: 800, height: 150)
        .background(.gray.opacity(0.3))
}
