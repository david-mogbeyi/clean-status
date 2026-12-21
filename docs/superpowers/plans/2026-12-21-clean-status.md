# Clean Status Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A one-screen iPhone app that re-encodes a picked photo or video so WhatsApp Status doesn't blur it, then opens the Share menu.

**Architecture:** SwiftUI app. Pure conversion logic is kept apart from the screen: presets, the maths for splitting long videos, output size, a photo converter (ImageIO) and a video converter (AVAssetReader → AVAssetWriter with a video composition for rotation, scaling and HDR→SDR). The Xcode project is generated from a committed `project.yml` by XcodeGen. The generated `.xcodeproj` and the signing settings stay out of git.

**Tech Stack:** Swift (5 language mode), SwiftUI, PhotosUI, AVFoundation, ImageIO, XCTest, XcodeGen, Xcode 26.6, iOS Simulator "iPhone 17" (iOS 26.5).

**Spec:** `docs/superpowers/specs/2026-12-21-clean-status-design.md`

## Global Constraints

- iPhone only, minimum iOS 17.0. Bundle ID `com.ingena.cleanstatus`. Display name "Clean Status".
- Apple frameworks only, no third-party packages. XcodeGen is a dev tool on the Mac, not a dependency.
- No Apple account details in git: `DEVELOPMENT_TEAM` lives only in the git-ignored `Config/Signing.local.xcconfig`. The generated `CleanStatus.xcodeproj` is git-ignored.
- Video output: H.264 + AAC in MP4, 30 fps, AAC 128 kbps, every part ≤ 60 s.
- Presets (video long edge / video bit rate / photo short edge / JPEG quality): `standard` 1280 / 3 Mbps / 1080 / 0.9; `hd` (**default**) 1920 / 6 Mbps / 1440 / 0.92; `max` 1920 / 10 Mbps / 2160 / 0.95.
- No network, no watermark, no limits.
- Atomic commits: one logical change per commit.

Test command used throughout (referred to as **TEST**):
`xcodebuild test -project CleanStatus.xcodeproj -scheme CleanStatus -destination 'platform=iOS Simulator,name=iPhone 17' -quiet`

## Review Focus

1. **HDR iPhone video**, the iPhone's default recording format (10-bit HLG / Dolby Vision). Output must be SDR Rec.709 and must not look washed out. Pinned in Task 4: the composition and writer use Rec.709 color properties.
2. **Portrait video recorded on iPhone** (stored landscape with a 90° rotation). Output must play upright in portrait (1080×1920 at `hd`), not sideways. Pinned in Task 4.
3. **Video with no audio track.** Conversion must succeed, producing video only. Pinned in Task 4.
4. **Source smaller than the preset** (for example 640×360). No upscaling, and dimensions stay even. Pinned in Task 2.
5. **Photo with EXIF rotation or in HEIC format.** Output is an upright JPEG. Pinned in Task 3.

---

### Task 1: Project scaffold and signing setup

**Files:**
- Create: `project.yml`, `Config/Base.xcconfig`, `Config/Signing.local.xcconfig.example`, `CleanStatus/App/CleanStatusApp.swift`, `CleanStatus/App/ContentView.swift` (placeholder text), `CleanStatusTests/SmokeTests.swift`, `README.md`
- Modify: `.gitignore` (add `CleanStatus.xcodeproj/`)

**Interfaces:**
- Produces: scheme `CleanStatus` with app target `CleanStatus` and unit-test target `CleanStatusTests` (hosted by the app), both using `Config/Base.xcconfig`.

- [ ] **Step 1:** `brew install xcodegen`. Check: `xcodegen --version` prints a version.
- [ ] **Step 2:** Write `Config/Base.xcconfig` with `#include? "Signing.local.xcconfig"`, `CODE_SIGN_STYLE = Automatic`, `PRODUCT_BUNDLE_IDENTIFIER = com.ingena.cleanstatus`, `IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `TARGETED_DEVICE_FAMILY = 1`, `SWIFT_VERSION = 5.0` (Swift 5 language mode avoids strict-concurrency friction with AVFoundation callbacks). Write `Config/Signing.local.xcconfig.example` containing `DEVELOPMENT_TEAM = YOUR_TEAM_ID`. Write a local `Config/Signing.local.xcconfig` with your real Apple developer team ID. Never commit it, and check with `git status` that it doesn't appear.
- [ ] **Step 3:** Write `project.yml`: targets `CleanStatus` (application, sources `CleanStatus`, Info.plist keys `CFBundleDisplayName = Clean Status`, `NSPhotoLibraryUsageDescription = "Pick the photo or video you want to post."`, `UILaunchScreen = {}`, portrait only) and `CleanStatusTests` (bundle.unit-test, host app `CleanStatus`). Add `CleanStatus.xcodeproj/` to `.gitignore`.
- [ ] **Step 4:** Write `SmokeTests.testAppTargetLoads()` asserting `Bundle.main.bundleIdentifier == "com.ingena.cleanstatus"`. Run `xcodegen generate` and then **TEST**. Expected: `** TEST SUCCEEDED **`.
- [ ] **Step 5:** Write `README.md`: what the app does, the one-time setup (`brew install xcodegen`, copy the example xcconfig and fill in the team ID, `xcodegen generate`), and how to install on a phone over USB.
- [ ] **Step 6:** Commit in three parts: `Ignore generated Xcode project and local signing config` (.gitignore), `Add XcodeGen project and build settings` (project.yml, Config/*, app shell, smoke test), `Add README with setup and install steps`.

### Task 2: Conversion presets and the maths for size and splitting

**Files:**
- Create: `CleanStatus/Conversion/ConversionPreset.swift`, `CleanStatus/Conversion/VideoSegments.swift`, `CleanStatus/Conversion/OutputGeometry.swift`
- Test: `CleanStatusTests/ConversionPresetTests.swift`, `CleanStatusTests/VideoSegmentsTests.swift`, `CleanStatusTests/OutputGeometryTests.swift`

**Interfaces:**
- Produces:
  - `enum ConversionPreset: String, CaseIterable, Sendable { case standard, hd, max }` with `static let default: ConversionPreset = .hd`, with `videoLongEdge: Int`, `videoBitRate: Int`, `photoShortEdge: Int`, `jpegQuality: Double`, `displayName: String` ("Standard" / "HD" / "Max"). Also `static let frameRate = 30`, `static let audioBitRate = 128_000`, `static let maxSegmentSeconds: Double = 60`.
  - `func videoSegments(duration: Double, maxLength: Double = ConversionPreset.maxSegmentSeconds) -> [ClosedRange<Double>]`
  - `func outputVideoSize(displaySize: CGSize, maxLongEdge: Int) -> CGSize`. `displaySize` is the size after rotation.

- [ ] **Step 1: Write failing tests**
  - Presets: `standard` → 1280 / 3_000_000 / 1080 / 0.9; `hd` → 1920 / 6_000_000 / 1440 / 0.92; `max` → 1920 / 10_000_000 / 2160 / 0.95; `ConversionPreset.default == .hd`.
  - Segments (even split, n = ceil(duration / 60), parts of duration / n): `videoSegments(duration: 45)` == `[0...45]`; `60` → `[0...60]`; `61` → `[0...30.5, 30.5...61]`; `150` → three parts of 50 s; `0` → `[]`.
  - Geometry: `(1920,1080), 1280` → `(1280,720)`; `(1080,1920), 1280` → `(720,1280)`; `(640,360), 1280` → `(640,360)` (no upscale); `(1001,563), 1280` → `(1000,562)` (even, never larger); `(3840,2160), 1920` → `(1920,1080)`.
- [ ] **Step 2:** Run **TEST**. Expected: build fails or the tests fail, because the symbols don't exist yet.
- [ ] **Step 3:** Implement the three files. Geometry: scale = min(1, maxLongEdge / longEdge), multiply both sides, then round each down to an even integer.
- [ ] **Step 4:** Run **TEST**. Expected: `** TEST SUCCEEDED **`.
- [ ] **Step 5:** Commit in three parts, one per file and its tests: `Add conversion presets`, `Split long videos into even parts of at most 60 seconds`, `Compute output video size without upscaling`.

### Task 3: Photo converter

**Files:**
- Create: `CleanStatus/Conversion/PhotoConverter.swift`
- Test: `CleanStatusTests/PhotoConverterTests.swift`

**Interfaces:**
- Consumes: `ConversionPreset.photoShortEdge`, `.jpegQuality` (tests below use `.standard`, short edge 1080)
- Produces: `enum PhotoConverter { static func convert(_ data: Data, preset: ConversionPreset, to directory: URL) throws -> URL }` returns a `.jpg` file URL. Throws `ConversionError.unreadableImage`. `enum ConversionError: Error { case unreadableImage, unreadableVideo, exportFailed(String) }` lives in this file.

- [ ] **Step 1: Write failing tests.** Make the test fixtures in code with ImageIO (`CGImageDestination`):
  - `testLandscapeJPEGIsScaledToShortEdge1080`: 4000×3000 JPEG → output 1440×1080, UTType `.jpeg`.
  - `testEXIFRotatedPhotoComesOutUpright`: 4000×3000 JPEG with `kCGImagePropertyOrientation = 6` → output 1080×1440, and the output's orientation property is absent or 1.
  - `testHEICIsConvertedToJPEG`: 3000×4000 HEIC (`UTType.heic`) → JPEG 1080×1440.
  - `testSmallPhotoIsNotUpscaled`: 800×600 → 800×600.
  - `testGarbageDataThrowsUnreadableImage`.
- [ ] **Step 2:** Run **TEST**. Expected: the new tests fail.
- [ ] **Step 3:** Implement with `CGImageSourceCreateThumbnailAtIndex`, using options `kCGImageSourceCreateThumbnailFromImageAlways`, `kCGImageSourceCreateThumbnailWithTransform: true`, and `kCGImageSourceThumbnailMaxPixelSize` = long edge × (photoShortEdge / shortEdge), capped at the original long edge. The short edge comes from the upright dimensions. Write with `CGImageDestination` and `kCGImageDestinationLossyCompressionQuality: jpegQuality`. The file name is a UUID.
- [ ] **Step 4:** Run **TEST**. Expected: `** TEST SUCCEEDED **`.
- [ ] **Step 5:** Commit `Convert photos to upright 1080px JPEGs`.

### Task 4: Video converter

**Files:**
- Create: `CleanStatus/Conversion/VideoConverter.swift`
- Test: `CleanStatusTests/VideoConverterTests.swift`, `CleanStatusTests/TestVideoFactory.swift` (writes synthetic MP4s with AVAssetWriter: given size, duration, optional 90° `preferredTransform`, optional silent AAC track)

**Interfaces:**
- Consumes: `ConversionPreset`, `videoSegments`, `outputVideoSize`, `ConversionError`
- Produces: `enum VideoConverter { static func convert(_ source: URL, preset: ConversionPreset, to directory: URL, progress: @Sendable (Double) -> Void) async throws -> [URL] }` returns one MP4 per segment, in order. `progress` runs from 0 to 1 across all parts.

- [ ] **Step 1: Write failing tests**
  - `testHDKeeps1080p`: 1920×1080, 3 s, with audio, preset `.hd` → 1 file. Video track natural size (1920,1080). Duration 3 ± 0.1 s. Has an audio track.
  - `testStandardScalesTo720p`: same source, preset `.standard` → natural size (1280,720), identity transform.
  - `testRotatedPortraitComesOutUpright`: 1920×1080 with 90° transform, preset `.hd` → natural size (1080,1920), identity transform.
  - `testVideoWithoutAudioSucceeds`: no audio track → 1 file, 0 audio tracks.
  - `testLongVideoIsSplitIntoParts`: 65 s, 160×90 (to keep it fast) → 2 files, each 32.5 ± 0.1 s.
  - `testOutputUsesRec709`: the output video's format description has color primaries `ITU_R_709_2`, transfer function `ITU_R_709_2` and YCbCr matrix `ITU_R_709_2`.
  - `testProgressReachesOne`: the last progress value is 1.0.
- [ ] **Step 2:** Run **TEST**. Expected: the new tests fail.
- [ ] **Step 3:** Implement. For each segment, create an `AVAssetReader` with `timeRange`.
  - Video: `AVAssetReaderVideoCompositionOutput` with an `AVMutableVideoComposition`. Set `renderSize` to `outputVideoSize(displaySize:maxLongEdge:)`, where `displaySize` is the natural size with `preferredTransform` applied. Set a layer instruction that applies `preferredTransform`, then a scale to fit the render size. Set `frameDuration` = 1/30, and `colorPrimaries`, `colorTransferFunction` and `colorYCbCrMatrix` = Rec.709.
  - Writer video input: `AVVideoCodecType.h264`, `AVVideoAverageBitRateKey: preset.videoBitRate`, `AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel`, `AVVideoMaxKeyFrameIntervalKey: 30`, `AVVideoColorPropertiesKey` Rec.709.
  - Audio, only if the source has an audio track: reader output as linear PCM, writer AAC at 44.1 kHz stereo and `ConversionPreset.audioBitRate`.
  - Use `AVFileType.mp4` with `shouldOptimizeForNetworkUse = true`. On failure, delete the partial files and throw `exportFailed(writer.error description)`.
- [ ] **Step 4:** Run **TEST**. Expected: `** TEST SUCCEEDED **`.
- [ ] **Step 5:** Commit in two parts: `Add synthetic test video factory`, `Re-encode videos to WhatsApp-friendly H.264 in 60-second parts`.

### Task 5: The screen, Share menu and quality switch

**Files:**
- Create: `CleanStatus/App/TempStore.swift`, `CleanStatus/App/ShareSheet.swift`, `CleanStatus/App/PickedMedia.swift`, `CleanStatus/App/ConvertModel.swift`
- Modify: `CleanStatus/App/ContentView.swift`, `CleanStatus/App/CleanStatusApp.swift`
- Test: `CleanStatusTests/TempStoreTests.swift`

**Interfaces:**
- Consumes: `PhotoConverter.convert`, `VideoConverter.convert`, `ConversionPreset`
- Produces:
  - `enum TempStore { static var directory: URL; static func clear() }`. The directory is `FileManager.temporaryDirectory/CleanStatus`, and `clear()` removes and recreates it.
  - `enum PickedMedia { case photo(Data), video(URL) }`. Video is loaded through a `Transferable` `FileRepresentation` that copies into `TempStore.directory`.
  - `@MainActor @Observable final class ConvertModel` with `preset` (persisted in `@AppStorage("preset")`, default `ConversionPreset.default`), `state: idle | converting(Double) | ready([URL]) | failed(String)`, and `func convert(_ media: PickedMedia) async`.

- [ ] **Step 1:** Write `TempStoreTests.testClearRemovesOldFiles`: write a file into `TempStore.directory`, call `clear()`, and assert the directory exists and is empty. Run **TEST** and expect a failure.
- [ ] **Step 2:** Implement `TempStore`. Call `TempStore.clear()` in `CleanStatusApp.init`. Run **TEST** and expect `** TEST SUCCEEDED **`. Commit `Clear temporary files on launch`.
- [ ] **Step 3:** Build the screen from the spec sketch:
  - Title "Clean Status".
  - A preview of the picked item (an image, or the first video frame through `AVAssetImageGenerator`).
  - A `PhotosPicker` labelled "Pick photo or video", filtering `.any(of: [.images, .videos])`.
  - A "Convert & Share" button, disabled until something is picked.
  - A `ProgressView(value:)` while converting.
  - On `ready`, present `ShareSheet(items: urls)` (a `UIActivityViewController` wrapper).
  - On `failed`, an alert with the message.
  - Hidden quality switch: a long-press on the title opens a `confirmationDialog` listing `ConversionPreset.allCases` by `displayName`, with the current one marked.
  - When a video has more than one part, show "Your video was split into N parts. Post them in order." above the button.
- [ ] **Step 4: Verify on the simulator.** `xcodegen generate`, then `xcodebuild build -project CleanStatus.xcodeproj -scheme CleanStatus -destination 'platform=iOS Simulator,name=iPhone 17' -quiet` should print no errors. Then boot the iPhone 17 simulator and install the app. Add a sample video with `xcrun simctl addmedia`, pick it, tap Convert & Share, and confirm the Share menu opens with the converted file. Take a screenshot with `xcrun simctl io booted screenshot`.
- [ ] **Step 5:** Commit in three parts: `Add Share menu wrapper`, `Add photo/video picking and conversion model`, `Build the main screen with hidden quality switch`.

### Task 6: Install on the phone and tune against PureStatus (with the owner)

**Files:**
- Modify: `README.md` (record the preset that won), and `ConversionPreset.swift` only if the numbers change.

- [ ] **Step 1:** Plug in the friend's iPhone and trust the Mac. Turn on Developer Mode on the phone: Settings → Privacy & Security → Developer Mode. Run `xcrun devicectl list devices` and check that the phone is listed.
- [ ] **Step 2:** Run `xcodebuild -project CleanStatus.xcodeproj -scheme CleanStatus -destination 'platform=iOS,name=<phone name>' -allowProvisioningUpdates build`. Then install with `xcrun devicectl device install app --device <id> <path to CleanStatus.app>`. Expected: the app opens on the phone.
- [ ] **Step 3:** With the owner, post the same food video three ways to a test Status: through PureStatus and Clean Status HD, Max and Standard. Compare the results on a second phone, and do the same with a photo. Keep the best-looking preset as the default.
- [ ] **Step 4:** If the default changes, update `ConversionPreset` and its tests, then run **TEST**. Commit `Make <preset> the default after side-by-side test`. Record the result in the README and commit `Document install and tuning results`. Push.
