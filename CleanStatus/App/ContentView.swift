import AVFoundation
import PhotosUI
import SwiftUI

struct ContentView: View {
    @State private var model = ConvertModel()
    @State private var pickerItem: PhotosPickerItem?
    @State private var media: PickedMedia?
    @State private var preview: UIImage?
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var shareItems: [URL]?
    @State private var showingQuality = false

    var body: some View {
        VStack(spacing: 20) {
            Text("Clean Status")
                .font(.largeTitle.bold())
                .onLongPressGesture { showingQuality = true }
                .accessibilityHint("Long-press to change quality")

            previewArea

            if case .ready(let urls) = model.state, urls.count > 1 {
                Text("Your video was split into \(urls.count) parts. Post them in order.")
                    .font(.callout)
                    .multilineTextAlignment(.center)
            }

            if case .converting(let fraction) = model.state {
                ProgressView(value: fraction) { Text("Converting in \(model.preset.displayName)…") }
            }

            // .current hands over the original file, so iOS doesn't re-compress it before we do.
            PhotosPicker(selection: $pickerItem, matching: .any(of: [.images, .videos]), preferredItemEncoding: .current) {
                Label("Pick photo or video", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(model.isConverting)

            Button {
                Task { await convertAndShare() }
            } label: {
                Label("Convert & Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(media == nil || model.isConverting || isLoading)
        }
        .padding()
        .onChange(of: pickerItem) { _, item in
            Task { await load(item) }
        }
        .confirmationDialog("Quality", isPresented: $showingQuality, titleVisibility: .visible) {
            ForEach(ConversionPreset.allCases, id: \.self) { preset in
                Button(preset == model.preset ? "✓ \(preset.displayName)" : preset.displayName) {
                    model.preset = preset
                }
            }
        }
        .sheet(isPresented: Binding(get: { shareItems != nil }, set: { if !$0 { shareItems = nil } })) {
            if let shareItems { ShareSheet(items: shareItems).presentationDetents([.medium, .large]) }
        }
        .alert("Couldn't convert", isPresented: Binding(get: { alertMessage != nil }, set: { if !$0 { dismissAlert() } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage ?? "")
        }
    }

    @ViewBuilder
    private var previewArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground))
            if let preview {
                Image(uiImage: preview).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 16))
            } else if isLoading {
                ProgressView()
            } else {
                Text("Pick a food photo or video").foregroundStyle(.secondary)
            }
            if case .video = media {
                Image(systemName: "play.circle.fill").font(.system(size: 48)).foregroundStyle(.white.opacity(0.9))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var alertMessage: String? {
        if let loadError { return loadError }
        if case .failed(let message) = model.state { return message }
        return nil
    }

    private func dismissAlert() {
        loadError = nil
        if case .failed = model.state { model.state = .idle }
    }

    private func load(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        isLoading = true
        media = nil
        preview = nil
        model.state = .idle
        defer { isLoading = false }
        do {
            if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }),
               let video = try await item.loadTransferable(type: PickedVideoFile.self) {
                media = .video(video.url)
                preview = await thumbnail(for: video.url)
            } else if let data = try await item.loadTransferable(type: Data.self) {
                media = .photo(data)
                preview = UIImage(data: data)
            } else {
                loadError = "That item couldn't be loaded. Try another one."
            }
        } catch {
            loadError = "That item couldn't be loaded. If it's in iCloud, wait for it to download and try again."
        }
    }

    private func convertAndShare() async {
        guard let media else { return }
        await model.convert(media)
        if case .ready(let urls) = model.state { shareItems = urls }
    }

    private func thumbnail(for url: URL) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1200, height: 1200)
        guard let image = try? await generator.image(at: .zero).image else { return nil }
        return UIImage(cgImage: image)
    }
}
