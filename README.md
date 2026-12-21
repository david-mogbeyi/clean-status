<p align="center">
  <img src="CleanStatus/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="128" alt="Clean Status icon: a white play button with sparkles on green">
</p>

<h1 align="center">Clean Status</h1>

<p align="center">
  <strong>Sharp WhatsApp Statuses from an iPhone.</strong><br>
  Pick a photo or video, tap once, and post it without the blur.
</p>

<p align="center">
  iOS 17+ · Swift &amp; SwiftUI · no third-party packages · works offline
</p>

---

WhatsApp re-compresses every Status, which is why food videos often come out soft. Clean Status re-encodes a photo or video into a file that survives that compression better, then hands it straight to WhatsApp.

It's a small private app for a food business, installed from a Mac over USB. It isn't on the App Store.

## How it works

1. **Pick** a photo or video from Photos.
2. Tap **Convert & Share**.
3. In the Share menu, choose **WhatsApp → My Status**. You can also choose **Save Video** and post it from inside WhatsApp.

The app has no limits, no watermark and no account.

> [!IMPORTANT]
> Set WhatsApp to HD once, or it will shrink everything anyway:
> **WhatsApp → Settings → Storage and data → Media upload quality → HD quality**.

## What it does to your media

| | |
|---|---|
| 🎬 **Video** | Re-encoded to 1080p H.264 at up to 20 Mbps, with 128 kbps AAC audio |
| ✂️ **Long videos** | Split into equal parts of at most 30 seconds. A 44-second video becomes two 22-second parts. Post them in order. |
| 🌗 **iPhone HDR** | Converted to standard colour so it doesn't look washed out |
| 🔄 **Portrait video** | Rotation is baked in so it always plays upright |
| 📷 **Photos** | Upright JPEG, up to full phone resolution, converted to sRGB so food colours stay vivid |
| 🗂 **Originals** | Picked straight from Photos, so iOS doesn't re-compress them first |

**Why 30-second parts?** WhatsApp seems to give each Status a similar amount of data however long it is. Shorter parts get more data per second and stay sharper, which is the same approach PureStatus takes.

## Quality settings

The app always opens on **Ultra**. To use Max for a single conversion, long-press the **Clean Status** title.

| Setting | Video | Photos | 30-second part | When to use it |
|---|---|---|---|---|
| **Ultra** (default) | 1080p, 20 Mbps\* | 3024 px wide, JPEG 0.98 | ~60 MB | Always: sharpest after upload |
| **Max** | 1080p, 10 Mbps | 2160 px wide, JPEG 0.95 | ~38 MB | When data or upload speed is tight |

\* Each part is capped at 60 MB so WhatsApp doesn't refuse it. A full 30-second part runs at about 16 Mbps.

### How Ultra was chosen

On 21 December 2026, the same food videos were posted to Status from an iPhone 16 and compared on a second phone. Ultra looked sharpest, ahead of Max, a 720p setting and PureStatus. The 720p and smaller settings were then removed. Those first tests ran with WhatsApp's upload quality on Standard. After switching WhatsApp to HD, Ultra was compared with Max again and still looked sharper.

## Setup (on the Mac)

You need Xcode, Homebrew and a paid Apple developer account.

```sh
brew install xcodegen
cp Config/Signing.local.xcconfig.example Config/Signing.local.xcconfig
# put your Apple team ID in Config/Signing.local.xcconfig
xcodegen generate
```

The Xcode project is generated from [`project.yml`](project.yml). `Config/Signing.local.xcconfig` and `CleanStatus.xcodeproj` are git-ignored, so Apple account details never reach the repo.

## Install on an iPhone

1. Plug the iPhone into the Mac, unlock it, and tap **Trust**.
2. Turn on **Settings → Privacy & Security → Developer Mode**, then restart the phone. The switch only appears after the phone has been connected to a Mac running Xcode.
3. Open `CleanStatus.xcodeproj` in Xcode, pick the iPhone as the run destination, and press **Run** (⌘R).

The install lasts about a year. When the app stops opening, plug the phone in and press **Run** again.

## Tests

```sh
xcodebuild test -project CleanStatus.xcodeproj -scheme CleanStatus \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

The tests convert real synthetic videos and photos. They cover the cases that broke similar apps:
- rotated portrait video
- HDR-tagged video
- video with no audio
- long videos that need splitting
- EXIF-rotated and HEIC photos
- Display P3 colour
- a conversion cancelled midway

## Project layout

```
CleanStatus/
  App/          SwiftUI screen, Share menu, picking, conversion state
  Conversion/   Presets, splitting, sizing, photo and video converters
  Resources/    App icon
CleanStatusTests/   Unit and conversion tests
Config/         Build settings (+ your local signing file)
tools/          make-icon.swift, which draws the app icon
docs/           Design and implementation plan
```

To redraw the icon: `swift tools/make-icon.swift sparkle CleanStatus/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png`
