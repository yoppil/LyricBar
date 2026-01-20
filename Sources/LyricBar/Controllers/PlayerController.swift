//
//  PlayerController.swift
//  LyricBar
//
//  Handles music player integration using MusicPlayer library
//

import Foundation
import Combine
import MusicPlayer
import AppKit

/// Supported music players
enum SupportedPlayer: String, CaseIterable, Identifiable {
    case automatic = "Automatic"
    case appleMusic = "Apple Music"
    case spotify = "Spotify"
    case systemMedia = "System Now Playing"
    
    var id: String { rawValue }
}

/// Playback state enum
enum PlayerState {
    case playing
    case paused
    case stopped
}

/// Controller for managing music player connections
@MainActor
final class PlayerController: ObservableObject {
    static let shared = PlayerController()
    
    // MARK: - Published Properties
    @Published private(set) var currentTrack: MusicTrack?
    @Published private(set) var playbackState: PlayerState = .stopped
    @Published private(set) var playbackTime: TimeInterval = 0
    @Published var selectedPlayer: SupportedPlayer = .automatic {
        didSet {
            if oldValue != selectedPlayer {
                handlePlayerSelection(selectedPlayer)
            }
        }
    }
    
    // MARK: - Private Properties
    private var nowPlayingPlayer: MusicPlayers.NowPlaying?
    private var currentPlayer: MusicPlayerProtocol?
    private var cancellables = Set<AnyCancellable>()
    private var playbackTimer: Timer?
    
    private init() {
        print("[PlayerController] Initializing...")
        setupNowPlaying()
    }
    
    // MARK: - Setup
    private func setupNowPlaying() {
        // Create individual players
        var players: [MusicPlayerProtocol] = []
        
        // Try SystemMedia first (system-wide now playing) - works with browsers
        if let systemMedia = MusicPlayers.SystemMedia() {
            print("[PlayerController] SystemMedia player created (available: \(MusicPlayers.SystemMedia.available))")
            players.append(systemMedia)
        } else {
            print("[PlayerController] SystemMedia NOT available")
        }
        
        // Try to create Scriptable players (AppleScript-based)
        if let appleMusic = MusicPlayers.Scriptable(name: .appleMusic) {
            print("[PlayerController] Apple Music player created")
            players.append(appleMusic)
        }
        
        if let spotify = MusicPlayers.Scriptable(name: .spotify) {
            print("[PlayerController] Spotify player created")
            players.append(spotify)
        }
        
        if players.isEmpty {
            print("[PlayerController] Warning: No players available!")
            return
        }
        
        // Create NowPlaying which automatically selects the active player
        nowPlayingPlayer = MusicPlayers.NowPlaying(players: players)
        currentPlayer = nowPlayingPlayer
        
        setupObservers()
        
        // Initial update
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.updateFromPlayer()
        }
    }
    
    private func setupObservers() {
        guard let player = currentPlayer else { return }
        
        // Observe track changes
        player.currentTrackWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] track in
                print("[PlayerController] Track will change: \(track?.title ?? "nil")")
                self?.handleTrackChange(track)
            }
            .store(in: &cancellables)
        
        // Observe playback state changes
        player.playbackStateWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                print("[PlayerController] Playback state will change: \(state)")
                self?.handlePlaybackStateChange(state)
            }
            .store(in: &cancellables)
        
        // Also poll periodically as a fallback
        Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateFromPlayer()
            }
            .store(in: &cancellables)
    }
    
    private func handlePlayerSelection(_ player: SupportedPlayer) {
        print("[PlayerController] Player selection changed to: \(player.rawValue)")
        
        // Cancel existing subscriptions
        cancellables.removeAll()
        stopPlaybackTimer()
        
        switch player {
        case .automatic:
            setupNowPlaying()
        case .appleMusic:
            if let appleMusic = MusicPlayers.Scriptable(name: .appleMusic) {
                currentPlayer = appleMusic
                setupObservers()
            }
        case .spotify:
            if let spotify = MusicPlayers.Scriptable(name: .spotify) {
                currentPlayer = spotify
                setupObservers()
            }
        case .systemMedia:
            if MusicPlayers.SystemMedia.available {
                if let systemMedia = MusicPlayers.SystemMedia() {
                    print("[PlayerController] SystemMedia initialized successfully")
                    currentPlayer = systemMedia
                    setupObservers()
                    
                    // Force immediate update
                    systemMedia.updatePlayerState()
                } else {
                    print("[PlayerController] SystemMedia init returned nil")
                }
            } else {
                print("[PlayerController] SystemMedia is NOT available on this system")
            }
        }
        
        updateFromPlayer()
    }
    
    private func handleTrackChange(_ track: MusicTrack?) {
        if track?.id != currentTrack?.id {
            currentTrack = track
            
            // Notify lyrics controller
            Task {
                await LyricsController.shared.trackChanged(track)
            }
        }
    }
    
    private func handlePlaybackStateChange(_ state: PlaybackState) {
        switch state {
        case .playing:
            if playbackState != .playing {
                playbackState = .playing
                startPlaybackTimer()
            }
            playbackTime = state.time
        case .paused(let time):
            playbackState = .paused
            playbackTime = time
            stopPlaybackTimer()
        case .stopped:
            playbackState = .stopped
            playbackTime = 0
            stopPlaybackTimer()
        case .fastForwarding(let time), .rewinding(let time):
            playbackState = .playing
            playbackTime = time
        }
    }
    
    private func updateFromPlayer() {
        guard let player = currentPlayer else {
            print("[PlayerController] No current player")
            return
        }
        
        // Force update player state
        player.updatePlayerState()
        
        let newTrack = player.currentTrack
        let newState = player.playbackState
        
        // Debug: Log player type
        if selectedPlayer == .systemMedia || selectedPlayer == .automatic {
            let playerType = String(describing: type(of: player))
            if newTrack == nil && newState == .stopped {
                print("[PlayerController] \(playerType) - No media detected. Make sure media is playing in browser.")
            }
        }
        
        // Only log when something meaningful changes
        let trackChanged = newTrack?.id != currentTrack?.id
        let stateChanged = !arePlaybackStatesEqual(playbackState, newState)
        
        if trackChanged || stateChanged {
            print("[PlayerController] Update - Track: \(newTrack?.title ?? "nil"), Artist: \(newTrack?.artist ?? "nil"), State: \(newState)")
        }
        
        handleTrackChange(newTrack)
        handlePlaybackStateChange(newState)
    }
    
    private func arePlaybackStatesEqual(_ local: PlayerState, _ remote: PlaybackState) -> Bool {
        switch (local, remote) {
        case (.playing, .playing), (.playing, .fastForwarding), (.playing, .rewinding):
            return true
        case (.paused, .paused):
            return true
        case (.stopped, .stopped):
            return true
        default:
            return false
        }
    }
    
    // MARK: - Playback Timer
    private func startPlaybackTimer() {
        guard playbackTimer == nil else { return }
        playbackTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickPlayback()
            }
        }
    }
    
    private func stopPlaybackTimer() {
        playbackTimer?.invalidate()
        playbackTimer = nil
    }
    
    private func tickPlayback() {
        if playbackState == .playing {
            playbackTime += 0.1
            LyricsController.shared.updatePlaybackTime(playbackTime)
        }
    }
    
    // MARK: - Playback Controls
    func play() {
        currentPlayer?.resume()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.updateFromPlayer()
        }
    }
    
    func pause() {
        currentPlayer?.pause()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.updateFromPlayer()
        }
    }
    
    func playPause() {
        currentPlayer?.playPause()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.updateFromPlayer()
        }
    }
    
    func skipToNextItem() {
        currentPlayer?.skipToNextItem()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.updateFromPlayer()
        }
    }
    
    func skipToPreviousItem() {
        currentPlayer?.skipToPreviousItem()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.updateFromPlayer()
        }
    }
}
