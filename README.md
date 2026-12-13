# Re:anime X for iOS

An independent iOS companion client inspired by [Re:anime X](https://github.com/ObitoAbyss/Re-Anime-X). Hybrid architecture: SwiftUI shell + WKWebView site experience + native AVKit playback and URLSession downloads.

> Unofficial project. Not affiliated with Re:ANIME or the original Android app. Respect the terms and rights of the services and media you access.

## Status
Early foundation. Includes SwiftUI shell, configurable HTTPS mirror, WKWebView, AVPlayer/PiP foundation, URLSession downloads, and unsigned IPA CI. FastStream, robust HLS track capture, MKV muxing, account profiles and extension support are future work.

## Build locally
Requires macOS, Xcode 16+, XcodeGen.
```sh
brew install xcodegen
xcodegen generate
xcodebuild -project ReAnimeX.xcodeproj -scheme ReAnimeX -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO build
```

Push to main or manually run **Build unsigned iOS IPA**. Unsigned IPA artifacts require a compatible signing/installation workflow; they are not directly installable on stock iOS.
Default website: https://reanime.to
