# Re:anime X for iOS

An independent native iOS companion client inspired by [Re:anime X for Android](https://github.com/ObitoAbyss/Re-Anime-X). It is not an official Re:ANIME application.

## Implemented
- SwiftUI navigation with native Liquid Glass effects on iOS 26+ and a material fallback on earlier supported releases.
- Configurable HTTPS site domains and a small on-device WebKit content blocker for common ad hosts.
- Native AVPlayer playback, audio/subtitle track selection where exposed by the media asset, system playback controls, double-tap seeking and native Picture in Picture.
- A native browser action to play the current HTML video source or download it.
- Background direct-file downloads and HLS offline packages via AVAssetDownloadURLSession.
- Downloads library with playback, sharing/export and deletion.
- Generated app icon and GitHub Actions unsigned IPA build.

## Build
Requires macOS, Xcode, Swift and XcodeGen.

\`\`\`sh
brew install xcodegen
swift Scripts/GenerateAppIcon.swift
xcodegen generate
xcodebuild -project ReAnimeX.xcodeproj -scheme ReAnimeX -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
\`\`\`

GitHub Actions builds on pushes and pull requests to main. The unsigned IPA is a build artifact and must be signed with your own certificate or compatible sideloading workflow before installation on a stock iPhone.

## Android parity roadmap
Remaining work includes a complete multi-account cookie/session manager, a maintained and user-configurable ad-block ruleset, FastStream-style segment prefetching, MKV muxing/export with multiple audio and subtitle tracks, chapter/intro/outro handling, configurable volume/brightness/seek gestures, and custom subtitle composition in PiP. iOS has different sandboxing and PiP APIs, so these need native implementations rather than copied Android APIs.

## Attribution and license
This iOS port is based on the feature set and behaviour of Re:anime X for Android by ObitoAbyss. Upstream is licensed under GNU GPL v3; this derivative is also released under GPL-3.0. See [LICENSE](LICENSE). Upstream source: https://github.com/ObitoAbyss/Re-Anime-X

Re:anime X is unofficial and is not affiliated with Re:ANIME. Use only services and content you are authorized to access.
