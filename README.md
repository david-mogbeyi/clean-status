# Clean Status

A small iPhone app that gets food photos and videos ready for WhatsApp Status without the blur. Pick a photo or video and tap **Convert & Share**. The app re-encodes it in HD, then opens the Share menu. Choose **WhatsApp → My Status**.

- No limits, no watermark, no account, works offline.
- Videos longer than 30 seconds are split into equal parts (a 44-second video becomes two 22-second parts). WhatsApp gives each Status a similar amount of data, so shorter parts stay sharper. Post them in order.
- A hidden quality switch is on the title: long-press **Clean Status** to switch to Max (1080p, 10 Mbps, smaller files) for one conversion. The app always opens on **Ultra** (1080p, 20 Mbps), the hard default.

**Before posting, set WhatsApp to HD once:** WhatsApp → Settings → Storage and data → Media upload quality → **HD quality**. WhatsApp re-encodes every Status.

**Tuning result (21 Dec 2026, iPhone 16):** Ultra (1080p, 20 Mbps) looked sharpest on Status, ahead of Max, a 720p setting and PureStatus. Ultra is the hard default; the 720p setting was removed.

This is a private app, installed from a Mac over USB. It isn't on the App Store.

## One-time setup (on the Mac)

You need Xcode, Homebrew and a paid Apple developer account.

```sh
brew install xcodegen
cp Config/Signing.local.xcconfig.example Config/Signing.local.xcconfig
# edit Config/Signing.local.xcconfig and put your Apple team ID in it
xcodegen generate
```

`Config/Signing.local.xcconfig` and the generated `CleanStatus.xcodeproj` are git-ignored, so your Apple account details never reach the repo.

## Run the tests

```sh
xcodebuild test -project CleanStatus.xcodeproj -scheme CleanStatus \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Install on an iPhone over USB

1. Plug the iPhone into the Mac, unlock it, and tap **Trust**.
2. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode** and let it restart.
3. Open `CleanStatus.xcodeproj` in Xcode, pick the iPhone as the run destination, and press **Run** (⌘R).

The install lasts about a year. When the app stops opening, plug the phone in and press Run again.
