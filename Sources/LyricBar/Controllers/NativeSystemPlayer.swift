//
//  NativeSystemPlayer.swift
//  LyricBar
//
//  Native MediaRemote framework integration for system-wide now playing detection
//

import Foundation
import Combine
import MusicPlayer

// MARK: - MediaRemote Framework Bridge

/// MediaRemote framework function declarations
/// These are private APIs from Apple's MediaRemote framework
@_silgen_name("MRMediaRemoteRegisterForNowPlayingNotifications")
func MRMediaRemoteRegisterForNowPlayingNotifications(_ queue: DispatchQueue)

@_silgen_name("MRMediaRemoteUnregisterForNowPlayingNotifications")
func MRMediaRemoteUnregisterForNowPlayingNotifications()

@_silgen_name("MRMediaRemoteGetNowPlayingInfo")
func MRMediaRemoteGetNowPlayingInfo(_ queue: DispatchQueue, _ completion: @escaping ([String: Any]) -> Void)

@_silgen_name("MRMediaRemoteGetNowPlayingApplicationIsPlaying")
func MRMediaRemoteGetNowPlayingApplicationIsPlaying(_ queue: DispatchQueue, _ completion: @escaping (Bool) -> Void)

@_silgen_name("MRMediaRemoteGetNowPlayingApplicationPlaybackState")
func MRMediaRemoteGetNowPlayingApplicationPlaybackState(_ queue: DispatchQueue, _ completion: @escaping (UInt32) -> Void)

/// Notification names
let kMRMediaRemoteNowPlayingInfoDidChangeNotification = "kMRMediaRemoteNowPlayingInfoDidChangeNotification"
let kMRMediaRemoteNowPlayingApplicationDidChangeNotification = "kMRMediaRemoteNowPlayingApplicationDidChangeNotification"
let kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification = "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification"

/// Dictionary keys for now playing info
let kMRMediaRemoteNowPlayingInfoTitle = "kMRMediaRemoteNowPlayingInfoTitle"
let kMRMediaRemoteNowPlayingInfoArtist = "kMRMediaRemoteNowPlayingInfoArtist"
let kMRMediaRemoteNowPlayingInfoAlbum = "kMRMediaRemoteNowPlayingInfoAlbum"
let kMRMediaRemoteNowPlayingInfoDuration = "kMRMediaRemoteNowPlayingInfoDuration"
let kMRMediaRemoteNowPlayingInfoElapsedTime = "kMRMediaRemoteNowPlayingInfoElapsedTime"

// MARK: - Native System Player

/// Native implementation of system-wide now playing detection using MediaRemote
@MainActor
final class NativeSystemPlayer: ObservableObject {
    
    // MARK: - Published Properties
    @Published private(set) var currentTrack: MusicTrack?
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var playbackTime: TimeInterval = 0
    
    // MARK: - Private Properties
    private let updateQueue = DispatchQueue(label: "com.lyricbar.mediaremote")
    private var observers: [NSObjectProtocol] = []
    
    // MARK: - Initialization
    
    init() {
        print("[NativeSystemPlayer] Initializing...")
        setupNotifications()
        updateNowPlayingInfo()
        print("[NativeSystemPlayer] Initialized successfully")
    }
    
    deinit {
        cleanup()
    }
    
    // MARK: - Setup
    
    private func setupNotifications() {
        // Register for MediaRemote notifications
        MRMediaRemoteRegisterForNowPlayingNotifications(updateQueue)
        
        // Observe info changes
        let infoObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name(rawValue: kMRMediaRemoteNowPlayingInfoDidChangeNotification),
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateNowPlayingInfo()
            }
        }
        observers.append(infoObserver)
        
        // Observe app changes
        let appObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name(rawValue: kMRMediaRemoteNowPlayingApplicationDidChangeNotification),
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateNowPlayingInfo()
            }
        }
        observers.append(appObserver)
        
        // Observe playback state changes
        let playbackObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name(rawValue: kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification),
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updatePlaybackState()
            }
        }
        observers.append(playbackObserver)
        
        print("[NativeSystemPlayer] Registered for MediaRemote notifications")
    }
    
    // MARK: - Update Methods
    
    private func updateNowPlayingInfo() {
        MRMediaRemoteGetNowPlayingInfo(updateQueue) { [weak self] info in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                
                guard !info.isEmpty else {
                    print("[NativeSystemPlayer] No media info available")
                    self.currentTrack = nil
                    return
                }
                
                let title = info[kMRMediaRemoteNowPlayingInfoTitle] as? String ?? ""
                let artist = info[kMRMediaRemoteNowPlayingInfoArtist] as? String ?? ""
                let album = info[kMRMediaRemoteNowPlayingInfoAlbum] as? String ?? ""
                let duration = info[kMRMediaRemoteNowPlayingInfoDuration] as? TimeInterval ?? 0
                let elapsed = info[kMRMediaRemoteNowPlayingInfoElapsedTime] as? TimeInterval ?? 0
                
                print("[NativeSystemPlayer] Track info - Title: \(title), Artist: \(artist), Album: \(album)")
                
                // Create a simple track object
                let track = SimpleTrack(
                    title: title,
                    artist: artist,
                    album: album,
                    duration: duration
                )
                
                self.currentTrack = track
                self.playbackTime = elapsed
            }
        }
    }
    
    private func updatePlaybackState() {
        MRMediaRemoteGetNowPlayingApplicationIsPlaying(updateQueue) { [weak self] isPlaying in
            Task { @MainActor [weak self] in
                self?.isPlaying = isPlaying
                print("[NativeSystemPlayer] Playback state: \(isPlaying ? "Playing" : "Paused")")
            }
        }
    }
    
    // MARK: - Public Methods
    
    func refreshNowPlaying() {
        updateNowPlayingInfo()
        updatePlaybackState()
    }
    
    // MARK: - Cleanup
    
    private func cleanup() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        MRMediaRemoteUnregisterForNowPlayingNotifications()
        print("[NativeSystemPlayer] Cleaned up")
    }
}

// MARK: - Simple Track Implementation

/// Simple track structure conforming to MusicTrack protocol
private struct SimpleTrack: MusicTrack {
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    
    var artwork: MusicPlayer.Artwork? { nil }
}
