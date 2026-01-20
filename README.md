# LyricBar

A modern lyrics display app for macOS, inspired by [LyricsX](https://github.com/ddddxxx/LyricsX).

![macOS](https://img.shields.io/badge/macOS-14.0+-blue)
![Swift](https://img.shields.io/badge/Swift-5.9+-orange)
![SwiftUI](https://img.shields.io/badge/SwiftUI-5.0-green)

## Features

- 🎵 **Music Player Integration**: Works with Apple Music, Spotify, and system-wide Now Playing
- 📝 **Auto Lyrics Search**: Automatically searches and downloads lyrics from various sources
- 🖥️ **Desktop Lyrics**: Beautiful floating lyrics overlay on your desktop
- 📊 **Menu Bar Lyrics**: Display current lyrics in the menu bar
- 🎨 **Customizable Appearance**: Font size, colors, shadow, and background options
- ⌨️ **Keyboard Shortcuts**: Quick access to toggle lyrics and adjust offset
- 💾 **Local Storage**: Saves lyrics locally for offline access
- 🌍 **Bilingual Support**: Shows translation when available

## Requirements

- macOS 14.0 (Sonoma) or later
- Xcode 15.0+ (for building)

## Installation

### Build from Source

1. Clone the repository:
```bash
git clone https://github.com/yourusername/LyricBar.git
cd LyricBar
```

2. Open the project in Xcode:
```bash
open Package.swift
```

3. Build and run (⌘R)

### Using Swift Package Manager

```bash
swift build
swift run LyricBar
```

## Usage

1. Launch LyricBar - it will appear in your menu bar
2. Play music in your preferred player (Apple Music, Spotify, etc.)
3. Lyrics will automatically be searched and displayed
4. Click the menu bar icon to access controls and settings

### Desktop Lyrics

- Enable/disable in Settings or via menu bar
- Drag to reposition (when draggable mode is enabled)
- Customize font, colors, and background in Settings

### Menu Bar Lyrics

- Enable/disable in Settings or via menu bar
- Current lyrics line scrolls in the menu bar

### Keyboard Shortcuts

Set up custom keyboard shortcuts in Settings > Shortcuts:
- Toggle Desktop Lyrics
- Toggle Menu Bar Lyrics
- Increase/Decrease Offset
- Search Lyrics

## Project Structure

```
Sources/LyricBar/
├── LyricBarApp.swift          # Main app entry point
├── Controllers/
│   ├── PlayerController.swift  # Music player integration
│   └── LyricsController.swift  # Lyrics management
├── Views/
│   ├── MenuBarView.swift       # Menu bar popover
│   ├── DesktopLyricsView.swift # Desktop overlay
│   ├── LyricsHUDView.swift     # Lyrics window
│   └── SettingsView.swift      # Preferences
├── Extensions/
│   ├── Lyrics+Extensions.swift
│   └── UserDefaults+Extensions.swift
└── Resources/
    ├── Assets.xcassets
    ├── Info.plist
    └── LyricBar.entitlements
```

## Dependencies

- [MusicPlayer](https://github.com/ddddxxx/MusicPlayer) - Music player integration
- [LyricsKit](https://github.com/ddddxxx/LyricsKit) - Lyrics fetching and parsing
- [SnapKit](https://github.com/SnapKit/SnapKit) - Auto Layout DSL
- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) - Keyboard shortcuts
- [Defaults](https://github.com/sindresorhus/Defaults) - UserDefaults wrapper

## Technologies

This project uses modern Apple technologies:

- **SwiftUI** - UI framework
- **Swift Concurrency** - async/await, actors
- **Combine** - Reactive programming
- **Swift Package Manager** - Dependency management

## Credits

This project is inspired by and based on [LyricsX](https://github.com/ddddxxx/LyricsX) by ddddxxx.

### Lyrics Sources

Lyrics are fetched from various sources via [LyricsKit](https://github.com/ddddxxx/LyricsKit):
- NetEase Music
- QQ Music
- Kugou
- And more...

## License

MIT License - See [LICENSE](LICENSE) for details.

## Disclaimer

All lyrics are property and copyright of their respective owners.
