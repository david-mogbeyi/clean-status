# Clean Status — design

## Intent
A private iPhone app for a friend's food business. They post food photos and videos to WhatsApp Status and want them to stay sharp. They use PureStatus today, but it rate-limits them. This app does the same job with no limits, watermark, account or network. It's installed from a Mac over USB and never goes to the App Store.

## Goals
- Pick a photo or video, then tap one button to get a version that WhatsApp Status won't visibly blur.
- Send it to WhatsApp from the app, through the iPhone Share menu (WhatsApp → My Status).
- No limits, no watermark, no sign-in, works offline.

## Non-goals
- App Store or TestFlight release, Android, analytics, accounts, paywall.
- Editing (filters, text, music). The phone's Photos app already does that.
- Posting automatically. WhatsApp has no API for that, so the user always taps "My Status" themselves.

## Anti-goals
- Output that looks worse than PureStatus, or worse than posting straight to WhatsApp.
- A flow that takes more taps than PureStatus.

## Constraints
- iPhone only, Swift + SwiftUI, Apple's own frameworks (AVFoundation, PhotosUI). No third-party packages.
- Signed with the owner's existing paid Apple developer team, installed over USB from Xcode 26.6. The install lasts about a year; reinstall to renew.
- No Apple account details in the repo. The team ID goes in a git-ignored `Config/Signing.local.xcconfig`, which the Xcode project includes. A committed `Config/Signing.local.xcconfig.example` shows the one line to fill in.
- WhatsApp Status plays at most 60 seconds of video per post. It re-compresses anything it thinks is too big or too high in bitrate.

## Approaches
1. **Native Swift app (chosen).** Uses the iPhone's built-in video encoder directly, with full control of resolution and bitrate. No extra packages.
2. Flutter, matching the existing customer app. Rejected: Flutter's main video library, ffmpeg_kit, was archived in 2025, so the app would have to call AVFoundation through Flutter's bridge to iOS anyway. Android support isn't needed.
3. Shortcut or home-screen web app. Rejected earlier: too little control over quality, or too slow in Safari.

## Design
One screen:

```
┌─────────────────────────────┐
│        Clean Status         │
│                             │
│   [ preview of picked item ]│
│                             │
│   [ Pick photo or video ]   │
│   [ Convert & Share ]       │
│   progress bar while busy   │
└─────────────────────────────┘
```

- **Pick:** the system photo picker (`PhotosPicker`), one item, photos or videos.
- **Video:** re-encode with `AVAssetWriter` to H.264 + AAC MP4. Use a portrait-friendly size, 30 fps, and a moderate bitrate (starting numbers under "Calls I made"). Rotation is fixed so the video plays upright. Videos over 60 seconds are split into ≤60-second parts, which are shared together in order.
- **Photo:** resize to WhatsApp's display size, then save as a high-quality JPEG with HEIC converted and orientation baked in.
- **Share:** the iPhone Share menu (`UIActivityViewController`) with the converted file(s). The user picks WhatsApp, then My Status.
- Temporary files are cleared on next launch.

## Calls I made (check these)
- **HD by default (owner's request: "HD and really really clear").** Three presets behind a hidden switch. **HD** is the default: 1080×1920, 30 fps, 6 Mbps H.264, 128 kbps AAC, photos 1440 px wide at JPEG 0.92. **Max** is 1080×1920 at 10 Mbps, photos 2160 px wide at 0.95. **Standard** is 720×1280 at 3 Mbps, photos 1080 px wide at 0.9, as a fallback if WhatsApp re-compresses the bigger files. These numbers are a starting point. We compare all three against PureStatus side by side on the friend's phone and keep the sharpest as the default.
- Videos longer than 60 seconds are split automatically rather than refused.
- Bundle ID is `com.ingena.cleanstatus` and the app name is "Clean Status". Minimum iOS version is 17.
- The project lives in `~/Downloads/clean-status` and is tracked in a public GitHub repo, `david-mogbeyi/clean-status`. The repo holds no secrets: signing uses Xcode's automatic signing, so no certificates or profiles are committed.

## Left to the builder
- Code structure, error messages, and the exact progress UI.
