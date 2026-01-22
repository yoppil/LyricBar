//
//  LyricsController.swift
//  LyricBar
//
//  Manages lyrics searching, loading, and display.
//

import Foundation
import Combine
import MusicPlayer

/// Controller for managing lyrics
@MainActor
final class LyricsController: ObservableObject {
    static let shared = LyricsController()
    
    // MARK: - Published Properties
    @Published private(set) var currentLyrics: Lyrics?
    @Published private(set) var currentLine: String?
    @Published private(set) var currentLineIndex: Int?
    @Published private(set) var nextLine: String?
    @Published private(set) var isSearching: Bool = false
    @Published private(set) var showTrackInfo: Bool = false  // 歌詞表示前に曲情報を表示するフラグ
    @Published var lyricsOffset: Int = 0 {
        didSet {
            currentLyrics?.offset = lyricsOffset
            currentLyrics?.metadata.needsPersist = true
            updateCurrentLine()
        }
    }
    
    // MARK: - Private Properties
    private var searchTask: Task<Void, Never>?
    private var currentTrack: MusicTrack?
    private var playbackTime: TimeInterval = 0
    private var cancellables = Set<AnyCancellable>()
    
    private init() {
        setupObservers()
    }
    
    private func setupObservers() {
        // Observe playback time changes from PlayerController
        PlayerController.shared.$playbackTime
            .receive(on: DispatchQueue.main)
            .sink { [weak self] time in
                self?.playbackTime = time
                self?.updateCurrentLine()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Track Management
    func trackChanged(_ track: MusicTrack?) async {
        print("[LyricsController] Track changed: \(track?.title ?? "nil") by \(track?.artist ?? "nil")")
        
        // Save pending lyrics if needed
        savePendingLyrics()
        
        // Reset state
        currentLyrics = nil
        currentLine = nil
        currentLineIndex = nil
        nextLine = nil
        lyricsOffset = 0
        showTrackInfo = true  // 曲が変わったら曲情報を表示開始
        
        guard let track = track else {
            print("[LyricsController] No track, returning")
            return
        }
        self.currentTrack = track
        
        // Try to load local lyrics first
        if let localLyrics = await loadLocalLyrics(for: track) {
            print("[LyricsController] Loaded local lyrics")
            self.currentLyrics = localLyrics
            self.lyricsOffset = localLyrics.offset
            updateCurrentLine()
            return
        }
        
        // Search online
        print("[LyricsController] Searching online for lyrics...")
        await searchLyrics(for: track)
    }
    
    // MARK: - Lyrics Loading
    private func loadLocalLyrics(for track: MusicTrack) async -> Lyrics? {
        let title = track.title ?? ""
        let artist = track.artist ?? ""
        
        guard !title.isEmpty else { return nil }
        
        let lyricsDirectory = getLyricsDirectory()
        let sanitizedTitle = sanitizeFilename(title)
        let sanitizedArtist = sanitizeFilename(artist)
        let fileName = "\(sanitizedTitle) - \(sanitizedArtist)"
        
        // Try LRCX first, then LRC
        let extensions = ["lrcx", "lrc"]
        
        for ext in extensions {
            let fileURL = lyricsDirectory.appendingPathComponent("\(fileName).\(ext)")
            if let content = try? String(contentsOf: fileURL, encoding: .utf8),
               let lyrics = Lyrics(lrcContent: content) {
                lyrics.metadata.localURL = fileURL
                lyrics.metadata.title = title
                lyrics.metadata.artist = artist
                return lyrics
            }
        }
        
        return nil
    }
    
    private func sanitizeFilename(_ name: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: ":/\\?%*|\"<>")
        return name.components(separatedBy: invalidCharacters).joined(separator: "_")
    }
    
    private func getLyricsDirectory() -> URL {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let lyricsDir = applicationSupport.appendingPathComponent("LyricBar/Lyrics")
        
        if !FileManager.default.fileExists(atPath: lyricsDir.path) {
            try? FileManager.default.createDirectory(at: lyricsDir, withIntermediateDirectories: true)
        }
        
        return lyricsDir
    }
    
    // MARK: - Lyrics Searching
    func searchLyrics(for track: MusicTrack) async {
        searchTask?.cancel()
        
        let title = track.title ?? ""
        let artist = track.artist ?? ""
        
        guard !title.isEmpty else { return }
        
        isSearching = true
        
        searchTask = Task {
            let request = LyricsSearchRequest(
                title: title,
                artist: artist,
                duration: track.duration ?? 0
            )
            
            let lyrics = await LyricsServiceManager.shared.searchBestLyrics(request: request)
            
            if !Task.isCancelled, let lyrics = lyrics {
                await MainActor.run {
                    self.currentLyrics = lyrics
                    self.lyricsOffset = lyrics.offset
                    self.updateCurrentLine()
                    
                    // Auto-save lyrics
                    Task {
                        await self.saveLyrics(lyrics)
                    }
                }
            }
            
            await MainActor.run {
                self.isSearching = false
            }
        }
    }
    
    func searchLyrics(title: String, artist: String, duration: TimeInterval = 0) async {
        searchTask?.cancel()
        isSearching = true
        
        searchTask = Task {
            let request = LyricsSearchRequest(
                title: title,
                artist: artist,
                duration: duration
            )
            
            let lyrics = await LyricsServiceManager.shared.searchBestLyrics(request: request)
            
            if !Task.isCancelled, let lyrics = lyrics {
                await MainActor.run {
                    self.currentLyrics = lyrics
                    self.lyricsOffset = lyrics.offset
                    self.updateCurrentLine()
                }
            }
            
            await MainActor.run {
                self.isSearching = false
            }
        }
    }
    
    // MARK: - Line Updates
    func updatePlaybackTime(_ time: TimeInterval) {
        playbackTime = time
        updateCurrentLine()
    }
    
    private func updateCurrentLine() {
        guard let lyrics = currentLyrics else {
            currentLine = nil
            currentLineIndex = nil
            nextLine = nil
            return
        }
        
        let adjustedTime = playbackTime + Double(lyricsOffset) / 1000.0 + lyrics.adjustedTimeDelay
        let (index, nextIdx) = lyrics[adjustedTime]
        
        if let index = index {
            currentLineIndex = index
            currentLine = lyrics.lines[index].content
            showTrackInfo = false  // 歌詞が表示されたら曲情報の表示を終了
            
            // Get next line
            if let nextIdx = nextIdx, nextIdx < lyrics.lines.count {
                nextLine = lyrics.lines[nextIdx].content
            } else if index + 1 < lyrics.lines.count {
                nextLine = lyrics.lines[index + 1].content
            } else {
                nextLine = nil
            }
        } else {
            currentLineIndex = nil
            currentLine = nil
            nextLine = nil
        }
    }
    
    // MARK: - Lyrics Persistence
    func savePendingLyrics() {
        guard let lyrics = currentLyrics, lyrics.metadata.needsPersist == true else { return }
        
        Task {
            await saveLyrics(lyrics)
        }
    }
    
    private func saveLyrics(_ lyrics: Lyrics) async {
        let title = lyrics.metadata.title ?? currentTrack?.title ?? ""
        let artist = lyrics.metadata.artist ?? currentTrack?.artist ?? ""
        
        guard !title.isEmpty else { return }
        
        let directory = getLyricsDirectory()
        let sanitizedTitle = sanitizeFilename(title)
        let sanitizedArtist = sanitizeFilename(artist)
        let fileName = "\(sanitizedTitle) - \(sanitizedArtist).lrc"
        let fileURL = directory.appendingPathComponent(fileName)
        
        do {
            let content = lyrics.description
            try content.write(to: fileURL, atomically: true, encoding: .utf8)
            lyrics.metadata.localURL = fileURL
            lyrics.metadata.needsPersist = false
        } catch {
            print("Error saving lyrics: \(error)")
        }
    }
    
    // MARK: - Offset Adjustment
    func increaseOffset() {
        lyricsOffset += 100 // 100ms
    }
    
    func decreaseOffset() {
        lyricsOffset -= 100 // 100ms
    }
    
    // MARK: - Manual Lyrics
    func setManualLyrics(_ content: String) {
        if let lyrics = Lyrics(lrcContent: content) {
            lyrics.metadata.title = currentTrack?.title
            lyrics.metadata.artist = currentTrack?.artist
            currentLyrics = lyrics
            lyricsOffset = lyrics.offset
            updateCurrentLine()
        }
    }
    
    func clearLyrics() {
        currentLyrics = nil
        currentLine = nil
        currentLineIndex = nil
        nextLine = nil
    }
}
