# Re:anime X for iOS

An independent native iOS companion client inspired by [Re:anime X for Android](https://github.com/ObitoAbyss/Re-Anime-X). It is not an official Re:ANIME application.

## Implemented
- SwiftUI navigation with native Liquid Glass effects on iOS 26+ and a material fallback on earlier supported releases.
- Configurable HTTPS site domains and an on-device WebKit content blocker for common ad hosts.
- Native AVPlayer playback, system playback controls, double-tap seeking and native Picture in Picture.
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
The Android edition also includes subtitle/audio rendition selection, custom gestures, intro/outro chapters, advanced PiP subtitle composition, FastStream segment prefetching, MKV mux/export, multi-account session isolation, extension support and richer domain/ad-block management. These require dedicated iOS implementations; Android-specific mpv, WebView and PiP APIs cannot simply be copied. The iOS port will add these incrementally and mark platform limitations clearly.

## Attribution and license
This iOS port is based on the feature set and behaviour of Re:anime X for Android by ObitoAbyss. Upstream is licensed under GNU GPL v3; this derivative is also released under GPL-3.0. See [LICENSE](LICENSE). Upstream source: https://github.com/ObitoAbyss/Re-Anime-X

Re:anime X is unofficial and is not affiliated with Re:ANIME. Use only services and content you are authorized to access.
