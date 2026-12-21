import CoreTransferable
import UniformTypeIdentifiers

/// What the user picked from Photos.
enum PickedMedia {
    case photo(Data)
    case video(URL)
}

/// Loads a picked video as a file copied into `TempStore`, so large videos never sit in memory.
struct PickedVideoFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { file in
            SentTransferredFile(file.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = TempStore.directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
            try FileManager.default.createDirectory(at: TempStore.directory, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedVideoFile(url: copy)
        }
    }
}
