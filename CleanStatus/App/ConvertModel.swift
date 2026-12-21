import Foundation
import Observation

@MainActor
@Observable
final class ConvertModel {
    enum State: Equatable {
        case idle
        case converting(Double)
        case ready([URL])
        case failed(String)
    }

    var state: State = .idle

    /// The chosen quality, remembered between launches. HD unless changed with the hidden switch.
    var preset: ConversionPreset {
        didSet { UserDefaults.standard.set(preset.rawValue, forKey: Self.presetKey) }
    }

    private static let presetKey = "preset"

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.presetKey).flatMap(ConversionPreset.init(rawValue:))
        preset = saved ?? .default
    }

    var isConverting: Bool {
        if case .converting = state { return true }
        return false
    }

    func convert(_ media: PickedMedia) async {
        state = .converting(0)
        let preset = preset
        let directory = TempStore.directory
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            switch media {
            case .photo(let data):
                let url = try await Task.detached(priority: .userInitiated) {
                    try PhotoConverter.convert(data, preset: preset, to: directory)
                }.value
                state = .ready([url])
            case .video(let source):
                let urls = try await VideoConverter.convert(source, preset: preset, to: directory) { fraction in
                    Task { @MainActor [weak self] in
                        guard let self, case .converting = self.state else { return }
                        self.state = .converting(fraction)
                    }
                }
                state = .ready(urls)
            }
        } catch ConversionError.unreadableImage {
            state = .failed("That photo couldn't be opened. Try another one.")
        } catch ConversionError.unreadableVideo {
            state = .failed("That video couldn't be opened. Try another one.")
        } catch {
            state = .failed("Something went wrong while converting. Please try again.")
        }
    }
}
