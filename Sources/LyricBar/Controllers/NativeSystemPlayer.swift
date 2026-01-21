//
//  NativeSystemPlayer.swift
//  LyricBar
//
//  Native MediaRemote framework integration for system-wide now playing detection
//

import Foundation
import Combine
import MusicPlayer

// MARK: - MediaRemote Framework Bridge (Dynamic Loading)

/// MediaRemote framework function pointers loaded at runtime
private final class MediaRemoteLoader: @unchecked Sendable {
    static let shared = MediaRemoteLoader()
    
    private var handle: UnsafeMutableRawPointer?
    private var isLoaded = false
    
    // Function pointers
    private var registerNotificationsPtr: (@convention(c) (DispatchQueue) -> Void)?
    private var unregisterNotificationsPtr: (@convention(c) () -> Void)?
    private var getNowPlayingInfoPtr: (@convention(c) (DispatchQueue, @escaping ([String: Any]) -> Void) -> Void)?
    private var getIsPlayingPtr: (@convention(c) (DispatchQueue, @escaping (Bool) -> Void) -> Void)?
    
    private init() {
        loadFramework()
    }
    
    private func loadFramework() {
        let frameworkPath = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        
        print("[MediaRemoteLoader] Attempting to load: \(frameworkPath)")
        
        guard let handle = dlopen(frameworkPath, RTLD_NOW) else {
            print("[MediaRemoteLoader] ❌ Failed to load MediaRemote framework")
            if let error = dlerror() {
                print("[MediaRemoteLoader] dlopen error: \(String(cString: error))")
            }
            return
        }
        
        print("[MediaRemoteLoader] ✅ Framework loaded successfully")
        self.handle = handle
        
        // Load function pointers
        guard let regPtr = dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications") else {
            print("[MediaRemoteLoader] ❌ Failed to load MRMediaRemoteRegisterForNowPlayingNotifications")
            return
        }
        registerNotificationsPtr = unsafeBitCast(regPtr, to: (@convention(c) (DispatchQueue) -> Void).self)
        
        guard let unregPtr = dlsym(handle, "MRMediaRemoteUnregisterForNowPlayingNotifications") else {
            print("[MediaRemoteLoader] ❌ Failed to load MRMediaRemoteUnregisterForNowPlayingNotifications")
            return
        }
        unregisterNotificationsPtr = unsafeBitCast(unregPtr, to: (@convention(c) () -> Void).self)
        
        guard let getInfoPtr = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo") else {
            print("[MediaRemoteLoader] ❌ Failed to load MRMediaRemoteGetNowPlayingInfo")
            return
        }
        getNowPlayingInfoPtr = unsafeBitCast(getInfoPtr, to: (@convention(c) (DispatchQueue, @escaping ([String: Any]) -> Void) -> Void).self)
        
        guard let isPlayingPtr = dlsym(handle, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") else {
            print("[MediaRemoteLoader] ❌ Failed to load MRMediaRemoteGetNowPlayingApplicationIsPlaying")
            return
        }
        getIsPlayingPtr = unsafeBitCast(isPlayingPtr, to: (@convention(c) (DispatchQueue, @escaping (Bool) -> Void) -> Void).self)
        
        isLoaded = registerNotificationsPtr != nil && getNowPlayingInfoPtr != nil
        
        if isLoaded {
            print("[MediaRemoteLoader] ✅ All MediaRemote functions loaded successfully")
        } else {
            print("[MediaRemoteLoader] ❌ Failed to load some MediaRemote functions")
        }
    }
    
    func registerForNotifications(_ queue: DispatchQueue) {
        registerNotificationsPtr?(queue)
    }
    
    func unregisterForNotifications() {
        unregisterNotificationsPtr?()
    }
    
    func getNowPlayingInfo(_ queue: DispatchQueue, completion: @escaping ([String: Any]) -> Void) {
        getNowPlayingInfoPtr?(queue, completion)
    }
    
    func getIsPlaying(_ queue: DispatchQueue, completion: @escaping (Bool) -> Void) {
        getIsPlayingPtr?(queue, completion)
    }
    
    var available: Bool {
        return isLoaded
    }
    
    deinit {
        if let handle = handle {
            dlclose(handle)
        }
    }
}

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
        
        guard MediaRemoteLoader.shared.available else {
            print("[NativeSystemPlayer] MediaRemote framework not available!")
            return
        }
        
        setupNotifications()
        updateNowPlayingInfo()
        print("[NativeSystemPlayer] Initialized successfully")
    }
    
    deinit {
        // Cleanup notifications synchronously
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        MediaRemoteLoader.shared.unregisterForNotifications()
    }
    
    // MARK: - Setup
    
    private func setupNotifications() {
        guard MediaRemoteLoader.shared.available else { return }
        
        // Register for MediaRemote notifications
        MediaRemoteLoader.shared.registerForNotifications(updateQueue)
        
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
        guard MediaRemoteLoader.shared.available else { return }
        
        MediaRemoteLoader.shared.getNowPlayingInfo(updateQueue) { [weak self] info in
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
                
                // Create a MusicTrack instance
                let track = MusicTrack(
                    id: "\(artist)-\(title)-\(album)",
                    title: title,
                    album: album,
                    artist: artist,
                    duration: duration,
                    fileURL: nil,
                    artwork: nil,
                    originalTrack: nil
                )
                
                self.currentTrack = track
                self.playbackTime = elapsed
            }
        }
    }
    
    private func updatePlaybackState() {
        guard MediaRemoteLoader.shared.available else { return }
        
        MediaRemoteLoader.shared.getIsPlaying(updateQueue) { [weak self] isPlaying in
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
}

