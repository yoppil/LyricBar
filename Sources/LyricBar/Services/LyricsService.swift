//
//  LyricsService.swift
//  LyricBar
//
//  Simple lyrics fetching service using web APIs.
//

import Foundation

// MARK: - Lyrics Provider Protocol
protocol LyricsProvider: Sendable {
    var name: String { get }
    func searchLyrics(title: String, artist: String, duration: TimeInterval) async throws -> [Lyrics]
}

// MARK: - Lyrics Search Request
struct LyricsSearchRequest {
    let title: String
    let artist: String
    let duration: TimeInterval
    
    init(title: String, artist: String, duration: TimeInterval = 0) {
        self.title = title
        self.artist = artist
        self.duration = duration
    }
}

// MARK: - Lyrics Service
actor LyricsServiceManager {
    static let shared = LyricsServiceManager()
    
    private let providers: [LyricsProvider] = [
        LRCLIBProvider(),        // Free, multilingual, synced lyrics
        MusixmatchProvider(),    // Large database, good coverage
    ]
    
    private init() {}
    
    func searchLyrics(request: LyricsSearchRequest) async -> [Lyrics] {
        var allLyrics: [Lyrics] = []
        
        print("[LyricsService] Searching for: '\(request.title)' by '\(request.artist)'")
        
        for provider in providers {
            do {
                print("[LyricsService] Trying provider: \(provider.name)")
                let lyrics = try await provider.searchLyrics(
                    title: request.title,
                    artist: request.artist,
                    duration: request.duration
                )
                print("[LyricsService] \(provider.name) returned \(lyrics.count) results")
                
                if !lyrics.isEmpty {
                    allLyrics.append(contentsOf: lyrics)
                    // If we found synced lyrics from the first provider, use them
                    if lyrics.first?.lines.count ?? 0 > 5 {
                        break
                    }
                }
            } catch {
                print("[LyricsService] Error from \(provider.name): \(error)")
            }
        }
        
        // Sort by quality
        allLyrics.sort { $0.quality > $1.quality }
        
        print("[LyricsService] Total results: \(allLyrics.count)")
        
        return allLyrics
    }
    
    func searchBestLyrics(request: LyricsSearchRequest) async -> Lyrics? {
        let results = await searchLyrics(request: request)
        if let best = results.first {
            print("[LyricsService] Best match: '\(best.metadata.title ?? "unknown")' with \(best.lines.count) lines")
        } else {
            print("[LyricsService] No lyrics found")
        }
        return results.first
    }
}

// MARK: - Musixmatch Provider (large lyrics database)
struct MusixmatchProvider: LyricsProvider {
    let name = "Musixmatch"
    
    // Musixmatch uses a token-based API
    private let baseURL = "https://apic-desktop.musixmatch.com/ws/1.1"
    private let defaultToken = "2203269256ff7abcb649269df00e14c833dbf4ddfb5b36a1aae8b0"
    
    func searchLyrics(title: String, artist: String, duration: TimeInterval) async throws -> [Lyrics] {
        // First search for the track
        guard let trackId = try await searchTrack(title: title, artist: artist, duration: duration) else {
            return []
        }
        
        // Then fetch lyrics
        if let lyrics = try await fetchLyrics(trackId: trackId) {
            return [lyrics]
        }
        
        return []
    }
    
    private func searchTrack(title: String, artist: String, duration: TimeInterval) async throws -> String? {
        var components = URLComponents(string: "\(baseURL)/track.search")!
        components.queryItems = [
            URLQueryItem(name: "app_id", value: "web-desktop-app-v1.0"),
            URLQueryItem(name: "usertoken", value: defaultToken),
            URLQueryItem(name: "q_track", value: title),
            URLQueryItem(name: "q_artist", value: artist),
            URLQueryItem(name: "page_size", value: "5"),
            URLQueryItem(name: "page", value: "1"),
            URLQueryItem(name: "s_track_rating", value: "desc"),
            URLQueryItem(name: "format", value: "json")
        ]
        
        if duration > 0 {
            components.queryItems?.append(URLQueryItem(name: "q_duration", value: String(Int(duration))))
            components.queryItems?.append(URLQueryItem(name: "f_has_subtitles", value: "1"))
        }
        
        guard let url = components.url else { return nil }
        
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.musixmatch.com/", forHTTPHeaderField: "Origin")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let message = json["message"] as? [String: Any],
              let body = message["body"] as? [String: Any],
              let trackList = body["track_list"] as? [[String: Any]] else {
            return nil
        }
        
        // Find best matching track
        let normalizedTitle = title.lowercased()
        let normalizedArtist = artist.lowercased()
        
        for item in trackList {
            guard let track = item["track"] as? [String: Any],
                  let trackName = track["track_name"] as? String,
                  let artistName = track["artist_name"] as? String,
                  let trackId = track["track_id"] as? Int else { continue }
            
            let trackMatches = trackName.lowercased().contains(normalizedTitle) ||
                               normalizedTitle.contains(trackName.lowercased())
            let artistMatches = artistName.lowercased().contains(normalizedArtist) ||
                                normalizedArtist.contains(artistName.lowercased())
            
            if trackMatches && artistMatches {
                print("[LyricsService] Musixmatch found: '\(trackName)' by '\(artistName)'")
                return String(trackId)
            }
        }
        
        // If no exact match, return first result
        if let firstItem = trackList.first,
           let track = firstItem["track"] as? [String: Any],
           let trackId = track["track_id"] as? Int {
            return String(trackId)
        }
        
        return nil
    }
    
    private func fetchLyrics(trackId: String) async throws -> Lyrics? {
        // Try to get synced lyrics (subtitles) first
        if let syncedLyrics = try await fetchSubtitles(trackId: trackId) {
            return syncedLyrics
        }
        
        // Fall back to regular lyrics
        var components = URLComponents(string: "\(baseURL)/track.lyrics.get")!
        components.queryItems = [
            URLQueryItem(name: "app_id", value: "web-desktop-app-v1.0"),
            URLQueryItem(name: "usertoken", value: defaultToken),
            URLQueryItem(name: "track_id", value: trackId),
            URLQueryItem(name: "format", value: "json")
        ]
        
        guard let url = components.url else { return nil }
        
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.musixmatch.com/", forHTTPHeaderField: "Origin")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let message = json["message"] as? [String: Any],
              let body = message["body"] as? [String: Any],
              let lyricsData = body["lyrics"] as? [String: Any],
              let lyricsBody = lyricsData["lyrics_body"] as? String,
              !lyricsBody.isEmpty else {
            return nil
        }
        
        let lyrics = Lyrics(content: lyricsBody)
        lyrics.metadata.source = name
        return lyrics
    }
    
    private func fetchSubtitles(trackId: String) async throws -> Lyrics? {
        var components = URLComponents(string: "\(baseURL)/track.subtitle.get")!
        components.queryItems = [
            URLQueryItem(name: "app_id", value: "web-desktop-app-v1.0"),
            URLQueryItem(name: "usertoken", value: defaultToken),
            URLQueryItem(name: "track_id", value: trackId),
            URLQueryItem(name: "subtitle_format", value: "lrc"),
            URLQueryItem(name: "format", value: "json")
        ]
        
        guard let url = components.url else { return nil }
        
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.musixmatch.com/", forHTTPHeaderField: "Origin")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let message = json["message"] as? [String: Any],
              let body = message["body"] as? [String: Any],
              let subtitle = body["subtitle"] as? [String: Any],
              let subtitleBody = subtitle["subtitle_body"] as? String,
              !subtitleBody.isEmpty else {
            return nil
        }
        
        // Parse LRC format
        guard let lyrics = Lyrics(lrcContent: subtitleBody) else { return nil }
        lyrics.metadata.source = name
        return lyrics
    }
}

// MARK: - LRCLIB Provider (free, multilingual lyrics database)
struct LRCLIBProvider: LyricsProvider {
    let name = "LRCLIB"
    
    private let baseURL = "https://lrclib.net/api"
    
    func searchLyrics(title: String, artist: String, duration: TimeInterval) async throws -> [Lyrics] {
        // First try exact match
        if let lyrics = try? await fetchExactMatch(title: title, artist: artist, duration: duration) {
            return [lyrics]
        }
        
        // Fall back to search
        return try await searchAndFetch(title: title, artist: artist)
    }
    
    private func fetchExactMatch(title: String, artist: String, duration: TimeInterval) async throws -> Lyrics? {
        var components = URLComponents(string: "\(baseURL)/get")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "artist_name", value: artist)
        ]
        
        if duration > 0 {
            components.queryItems?.append(URLQueryItem(name: "duration", value: String(Int(duration))))
        }
        
        guard let url = components.url else { return nil }
        
        var request = URLRequest(url: url)
        request.setValue("LyricBar/1.0", forHTTPHeaderField: "User-Agent")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            return nil
        }
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        
        return parseLRCLIBResult(json)
    }
    
    private func searchAndFetch(title: String, artist: String) async throws -> [Lyrics] {
        var components = URLComponents(string: "\(baseURL)/search")!
        components.queryItems = [
            URLQueryItem(name: "q", value: "\(title) \(artist)")
        ]
        
        guard let url = components.url else { return [] }
        
        var request = URLRequest(url: url)
        request.setValue("LyricBar/1.0", forHTTPHeaderField: "User-Agent")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        guard let results = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        
        let normalizedTitle = title.lowercased()
        let normalizedArtist = artist.lowercased()
        
        var allLyrics: [Lyrics] = []
        
        for result in results.prefix(5) {
            guard let trackName = result["trackName"] as? String,
                  let artistName = result["artistName"] as? String else { continue }
            
            // Check if matches
            let titleMatches = trackName.lowercased().contains(normalizedTitle) ||
                               normalizedTitle.contains(trackName.lowercased())
            let artistMatches = artistName.lowercased().contains(normalizedArtist) ||
                                normalizedArtist.contains(artistName.lowercased())
            
            if titleMatches && artistMatches {
                if let lyrics = parseLRCLIBResult(result) {
                    allLyrics.append(lyrics)
                }
            }
        }
        
        print("[LyricsService] LRCLIB found \(allLyrics.count) matching lyrics for '\(title)' by '\(artist)'")
        
        return allLyrics
    }
    
    private func parseLRCLIBResult(_ json: [String: Any]) -> Lyrics? {
        // Prefer synced lyrics
        if let syncedLyrics = json["syncedLyrics"] as? String, !syncedLyrics.isEmpty {
            guard let lyrics = Lyrics(lrcContent: syncedLyrics) else { return nil }
            lyrics.metadata.source = name
            if let title = json["trackName"] as? String {
                lyrics.metadata.title = title
            }
            if let artist = json["artistName"] as? String {
                lyrics.metadata.artist = artist
            }
            return lyrics
        }
        
        // Fall back to plain lyrics
        if let plainLyrics = json["plainLyrics"] as? String, !plainLyrics.isEmpty {
            let lyrics = Lyrics(content: plainLyrics)
            lyrics.metadata.source = name
            if let title = json["trackName"] as? String {
                lyrics.metadata.title = title
            }
            if let artist = json["artistName"] as? String {
                lyrics.metadata.artist = artist
            }
            return lyrics
        }
        
        return nil
    }
}

// MARK: - Lyrics Error
enum LyricsError: Error {
    case invalidURL
    case networkError
    case parsingError
    case notFound
}
