import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Monthly progress photos, stored only on the device.
struct PhotosSection: View {
    @Query(sort: \ProgressPhoto.date, order: .reverse) private var photos: [ProgressPhoto]
    @Environment(\.modelContext) private var context
    @State private var pick: PhotosPickerItem?
    @State private var viewing: ProgressPhoto?
    @Namespace private var zoom

    var body: some View {
        let thisMonth = photos.contains { Calendar.current.isDate($0.date, equalTo: .now, toGranularity: .month) }
        VStack(alignment: .leading, spacing: 14) {
            CardTitle(title: "Progress photos", symbol: "photo.on.rectangle.angled") {
                PhotosPicker(selection: $pick, matching: .images) {
                    Label("Add", systemImage: "plus")
                }
                .buttonStyle(.glass)
            }
            if !thisMonth {
                Badge(text: "This month's photo is due", symbol: "camera.fill", tint: .orange)
            }
            if photos.isEmpty {
                Text("One photo a month, same light and pose. Photos stay on this iPhone.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                    ForEach(photos) { photo in
                        Button { viewing = photo } label: {
                            Thumbnail(data: photo.imageData)
                                .aspectRatio(3 / 4, contentMode: .fill)
                                .clipShape(.rect(cornerRadius: 14, style: .continuous))
                                .overlay(alignment: .bottomLeading) {
                                    Text(photo.date.formatted(.dateTime.month(.abbreviated).year(.twoDigits)))
                                        .font(.caption2.weight(.semibold))
                                        .padding(6)
                                        .background(.ultraThinMaterial, in: .capsule)
                                        .padding(6)
                                }
                        }
                        .buttonStyle(PressableStyle())
                        .matchedTransitionSource(id: photo.persistentModelID, in: zoom)
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                context.delete(photo)
                                try? context.save()
                            }
                        }
                    }
                }
            }
        }
        .card()
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self), let jpeg = Self.downscaled(data) {
                    context.insert(ProgressPhoto(date: .now, imageData: jpeg))
                    try? context.save()
                }
                pick = nil
            }
        }
        .fullScreenCover(item: $viewing) { photo in
            PhotoViewer(photo: photo)
                .navigationTransition(.zoom(sourceID: photo.persistentModelID, in: zoom))
        }
    }

    static func downscaled(_ data: Data, maxSide: CGFloat = 1800) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }
}

private struct Thumbnail: View {
    let data: Data
    @State private var image: UIImage?

    var body: some View {
        Color(uiColor: .tertiarySystemFill)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .task(id: data.count) {
                // Decode off the main thread so scrolling stays smooth.
                let bytes = data
                let thumb = await Task.detached(priority: .userInitiated) {
                    UIImage(data: bytes)?.preparingThumbnail(of: CGSize(width: 300, height: 400))
                }.value
                withAnimation(.smooth) { image = thumb }
            }
    }
}

private struct PhotoViewer: View {
    let photo: ProgressPhoto
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let image = UIImage(data: photo.imageData) {
                    Image(uiImage: image).resizable().scaledToFit()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .navigationTitle(photo.date.formatted(.dateTime.month(.wide).year()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}
