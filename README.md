# Re:anime X for iOS

An independent native iOS companion client inspired by [Re:anime X for Android](https://github.com/ObitoAbyss/Re-Anime-X). It is not an official Re:ANIME application.

## Current iOS implementation

- SwiftUI navigation and Liquid Glass on iOS 26+ (material fallback on iOS 16+).
- Configurable HTTPS domains, built-in mirrors, and user-added domain entries.
- WebKit content blocking with built-in ad host rules and user-managed custom blocked hostnames.
- Separate named browser profiles. iOS 17+ uses distinct persistent WebKit website-data stores; iOS 16 uses isolated ephemeral stores.
- Native AVPlayer playback, system controls, Picture in Picture, audio/subtitle selection, double-tap seek, horizontal scrub gestures, vertical brightness/volume gestures, long-press 2× playback, and configurable seek intervals.
- Chapter navigation when the media asset exposes chapter metadata; configurable intro/outro skipping.
- Configurable AVPlayer forward-buffer duration.
- Background direct-file downloads and HLS offline packages, with playback/share/delete UI.
- GitHub Actions unsigned IPA build.

## Known platform limitations

This is not full Android feature parity yet:

- **FastStream-style segment prefetch:** AVPlayer owns HLS segment fetching. iOS exposes forward-buffer controls but not the same low-level segment scheduling/cache hooks. This project currently tunes AVPlayer buffering; it does not implement a separate FastStream cache engine.
- **MKV muxing/export:** not implemented. AVFoundation does not write Matroska files. A real MKV muxer (and codec/track compatibility layer) must be added and validated before this can be called complete.
- **Ad filtering:** the WebKit content-rule implementation blocks configured hostnames. It is not a full EasyList/uBlock-compatible cosmetic/network filter engine.
- **Media extraction:** direct HTML video URLs can be handed to the player/downloader. MSE/blob-backed streams and site-specific protected streams may not expose a downloadable URL.
- **Chapters:** navigation appears only when chapter metadata is present in the media asset. Custom chapter-file import is not implemented.
- **Profile isolation:** persistent per-profile WebKit stores require iOS 17+. On iOS 16 the fallback is private/ephemeral storage.

## Build

Requires macOS, Xcode, Swift and XcodeGen.

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project ReAnimeX.xcodeproj -scheme ReAnimeX -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
```

GitHub Actions builds on pushes and pull requests to main. The unsigned IPA is a build artifact and must be signed with your own certificate or compatible sideloading workflow before installation on a stock iPhone.

## Attribution and license

This iOS port is based on the feature set and behaviour of Re:anime X for Android by ObitoAbyss. Upstream is licensed under GNU GPL v3; this derivative is also released under GPL-3.0. See [LICENSE](LICENSE). Upstream source: https://github.com/ObitoAbyss/Re-Anime-X

Re:anime X is unofficial and is not affiliated with Re:ANIME. Use only services and content you are authorized to access.
