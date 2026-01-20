//
//  LyricsModels.swift
//  LyricBar
//
//  Simple lyrics data models.
//

import Foundation

// MARK: - Lyrics
public class Lyrics: CustomStringConvertible {
    public var lines: [LyricsLine]
    public var metadata: MetaData
    public var offset: Int = 0
    
    public var description: String {
        var result = ""
        
        // Write metadata
        if let title = metadata.title {
            result += "[ti:\(title)]\n"
        }
        if let artist = metadata.artist {
            result += "[ar:\(artist)]\n"
        }
        if let album = metadata.album {
            result += "[al:\(album)]\n"
        }
        if offset != 0 {
            result += "[offset:\(offset)]\n"
        }
        
        // Write lines
        for line in lines {
            let minutes = Int(line.position) / 60
            let seconds = Int(line.position) % 60
            let centiseconds = Int((line.position - Double(Int(line.position))) * 100)
            result += String(format: "[%02d:%02d.%02d]%@\n", minutes, seconds, centiseconds, line.content)
        }
        
        return result
    }
    
    public var adjustedTimeDelay: TimeInterval {
        return Double(offset) / 1000.0
    }
    
    public init?(lrcContent: String) {
        self.lines = []
        self.metadata = MetaData()
        
        let lrcLines = lrcContent.components(separatedBy: .newlines)
        let timeTagPattern = #"\[(\d{1,2}):(\d{2})\.(\d{2,3})\]"#
        let metaTagPattern = #"\[(ti|ar|al|by|offset):(.+)\]"#
        
        guard let timeRegex = try? NSRegularExpression(pattern: timeTagPattern),
              let metaRegex = try? NSRegularExpression(pattern: metaTagPattern) else {
            return nil
        }
        
        for lrcLine in lrcLines {
            let lineRange = NSRange(lrcLine.startIndex..., in: lrcLine)
            
            // Check for metadata tags
            if let metaMatch = metaRegex.firstMatch(in: lrcLine, range: lineRange) {
                if let tagRange = Range(metaMatch.range(at: 1), in: lrcLine),
                   let valueRange = Range(metaMatch.range(at: 2), in: lrcLine) {
                    let tag = String(lrcLine[tagRange])
                    let value = String(lrcLine[valueRange])
                    
                    switch tag {
                    case "ti": metadata.title = value
                    case "ar": metadata.artist = value
                    case "al": metadata.album = value
                    case "offset": offset = Int(value) ?? 0
                    default: break
                    }
                }
                continue
            }
            
            // Extract time tags and content
            var content = lrcLine
            var times: [TimeInterval] = []
            
            let matches = timeRegex.matches(in: lrcLine, range: lineRange)
            for match in matches {
                if let minRange = Range(match.range(at: 1), in: lrcLine),
                   let secRange = Range(match.range(at: 2), in: lrcLine),
                   let msRange = Range(match.range(at: 3), in: lrcLine) {
                    let minutes = Double(lrcLine[minRange]) ?? 0
                    let seconds = Double(lrcLine[secRange]) ?? 0
                    var milliseconds = Double(lrcLine[msRange]) ?? 0
                    
                    // Handle both 2-digit and 3-digit centiseconds
                    if String(lrcLine[msRange]).count == 2 {
                        milliseconds *= 10
                    }
                    
                    let time = minutes * 60 + seconds + milliseconds / 1000
                    times.append(time)
                }
            }
            
            // Remove time tags from content
            content = timeRegex.stringByReplacingMatches(
                in: content,
                range: NSRange(content.startIndex..., in: content),
                withTemplate: ""
            ).trimmingCharacters(in: .whitespaces)
            
            // Create lines for each time tag
            for time in times {
                if !content.isEmpty {
                    lines.append(LyricsLine(content: content, position: time))
                }
            }
        }
        
        // Sort lines by position
        lines.sort { $0.position < $1.position }
        
        if lines.isEmpty {
            return nil
        }
    }
    
    public init(lines: [LyricsLine] = [], metadata: MetaData = MetaData()) {
        self.lines = lines
        self.metadata = metadata
    }
    
    /// Initialize with plain text (non-synced lyrics)
    public init(content: String) {
        self.lines = []
        self.metadata = MetaData()
        
        // Split into lines and create lyrics lines with no timing
        let textLines = content.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        
        // Assign approximate timing (one line per 5 seconds)
        for (index, text) in textLines.enumerated() {
            let position = TimeInterval(index) * 5.0
            lines.append(LyricsLine(content: text, position: position))
        }
    }
    
    /// Get the current line index and next line index for a given playback time
    public subscript(time: TimeInterval) -> (current: Int?, next: Int?) {
        let enabledLines = lines.enumerated().filter { $0.element.enabled }
        
        guard !enabledLines.isEmpty else {
            return (nil, nil)
        }
        
        var currentIndex: Int?
        var nextIndex: Int?
        
        for (originalIndex, line) in enabledLines {
            if line.position <= time {
                currentIndex = originalIndex
            } else {
                nextIndex = originalIndex
                break
            }
        }
        
        return (currentIndex, nextIndex)
    }
    
    /// Calculate a quality score for the lyrics
    public var quality: Double {
        var score: Double = 0
        score += Double(lines.count) * 0.5
        
        if let source = metadata.source {
            switch source.lowercased() {
            case "netease": score += 10
            case "qqmusic": score += 8
            case "kugou": score += 6
            default: score += 2
            }
        }
        
        return score
    }
    
    // MARK: - MetaData
    public class MetaData {
        public var title: String?
        public var artist: String?
        public var album: String?
        public var source: String?
        public var localURL: URL?
        public var needsPersist: Bool = false
        public var translationLanguages: [String] = []
        
        public init() {}
    }
}

// MARK: - LyricsLine
public struct LyricsLine: Identifiable {
    public let id = UUID()
    public var content: String
    public var position: TimeInterval
    public var translation: String?
    
    public var enabled: Bool {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        if trimmed == "..." { return false }
        if trimmed.lowercased().contains("instrumental") { return false }
        if trimmed.lowercased().contains("music") && trimmed.count < 10 { return false }
        return true
    }
    
    public init(content: String, position: TimeInterval, translation: String? = nil) {
        self.content = content
        self.position = position
        self.translation = translation
    }
}
