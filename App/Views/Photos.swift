import AVFoundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Gör en bild lagom stor att skicka. Plats och annat som kameran sparar i bilden följer inte med.
enum Shrink {
    /// Större än så här gör inte att Claude ser bättre.
    private static let side = 1568

    static func jpeg(_ data: Data) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary
            guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
            let out = NSMutableData()
            guard let file = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
            return CGImageDestinationFinalize(file) ? out as Data : nil
        }.value
    }
}

/// Telefonens egen kamera.
struct Camera: UIViewControllerRepresentable {
    let done: (Data?) -> Void

    static var exists: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    static var refused: Bool { [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video)) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        camera.sourceType = .camera
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (Data?) -> Void
        init(done: @escaping (Data?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.95))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}

/// Bilderna i en fråga, med penndrag runt. Tryck på en för att se den stor.
struct PhotoStack: View {
    let ids: [String]

    var body: some View {
        if ids.count == 1 {
            PhotoView(id: ids[0], width: 230, height: 230)
        } else {
            LazyVGrid(columns: [GridItem(.fixed(124), spacing: 14), GridItem(.fixed(124))], alignment: .trailing, spacing: 14) {
                ForEach(ids, id: \.self) { PhotoView(id: $0, width: 124, height: 124) }
            }
            .frame(width: 262)
        }
    }
}

private struct PhotoView: View {
    @Environment(Store.self) private var store
    let id: String
    let width: Double
    let height: Double
    @State private var image: UIImage?
    @State private var missing = false
    @State private var large = false

    var body: some View {
        Button { large = true } label: {
            ZStack {
                Look.card
                if let image { Image(uiImage: image).resizable().scaledToFill() }
                if missing { Text("Bilden finns inte\npå telefonen").font(.ink(.small)).foregroundStyle(Look.muted).multilineTextAlignment(.center) }
            }
            .frame(width: width, height: height)
            .clipShape(.rect(cornerRadius: 22))
            .overlay { PenRing(radius: 22, start: 0.4, weight: 2.3, seed: 2).fill(Look.pen) }
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .disabled(image == nil)
        .accessibilityLabel("Bild. Tryck för att se den stor.")
        .task(id: id) {
            guard let data = await store.photo(id) else { missing = true; return }
            image = await UIImage(data: data)?.byPreparingForDisplay()
        }
        .fullScreenCover(isPresented: $large) {
            if let image { LargePhoto(image: image) }
        }
    }
}

private struct LargePhoto: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    @GestureState private var zoom = 1.0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Look.menu.ignoresSafeArea()
            Image(uiImage: image).resizable().scaledToFit()
                .scaleEffect(max(1, zoom))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gesture(MagnifyGesture().updating($zoom) { value, zoom, _ in zoom = value.magnification })
                .animation(.smooth, value: zoom)
                .accessibilityLabel("Bilden")
            RoundButton(label: "Stäng", icon: .close, kind: .solid) { dismiss() }.padding(16)
        }
        .preferredColorScheme(.dark)
    }
}

/// Bilder och filer som ligger i skrivfältet och väntar på frågan.
struct Waiting: View {
    @Environment(Store.self) private var store

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(store.photos) { photo in
                    Button { store.remove(photo) } label: {
                        ZStack(alignment: .topTrailing) {
                            if let image = UIImage(data: photo.data) { Image(uiImage: image).resizable().scaledToFill().frame(width: 72, height: 72).clipShape(.rect(cornerRadius: 14)) }
                            Icon(.close, size: 11).foregroundStyle(Look.text).padding(6).background(Look.card, in: .circle).padding(4)
                        }
                        .overlay { PenRing(radius: 14, start: 0.4, weight: 1.8, seed: 4).fill(Look.pen) }
                    }
                    .buttonStyle(Press())
                    .accessibilityLabel("Ta bort bilden")
                }
                ForEach(store.files, id: \.name) { file in
                    Button { store.files.removeAll { $0.name == file.name } } label: {
                        HStack(spacing: 6) {
                            Icon(.file, size: 18)
                            Text(file.name).lineLimit(1)
                            Icon(.close, size: 12)
                        }
                        .font(.ink(.small))
                        .foregroundStyle(Look.text)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                    }
                    .accessibilityLabel("Ta bort \(file.name)")
                }
            }
            .padding(6)
        }
        .scrollIndicators(.hidden)
    }
}

extension Demo {
    /// En påhittad krukväxt till skärmbilderna.
    @MainActor static func picture() -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: 600, height: 600)).jpegData(withCompressionQuality: 0.8) { context in
            func paint(_ color: UInt32, _ points: [(Double, Double)]) {
                let path = UIBezierPath()
                for (i, p) in points.enumerated() { i == 0 ? path.move(to: CGPoint(x: p.0, y: p.1)) : path.addLine(to: CGPoint(x: p.0, y: p.1)) }
                UIColor(Color(hex: color)).setFill()
                path.fill()
            }
            func leaf(_ color: UInt32, to tip: (Double, Double), _ bend: Double) {
                let path = UIBezierPath(), foot = CGPoint(x: 300, y: 330), end = CGPoint(x: tip.0, y: tip.1), middle = CGPoint(x: (300 + tip.0) / 2, y: (330 + tip.1) / 2)
                path.move(to: foot)
                path.addQuadCurve(to: end, controlPoint: CGPoint(x: middle.x - bend, y: middle.y - bend * 0.4))
                path.addQuadCurve(to: foot, controlPoint: CGPoint(x: middle.x + bend, y: middle.y + bend * 0.4))
                UIColor(Color(hex: color)).setFill()
                path.fill()
            }
            paint(0xDCE5E3, [(0, 0), (600, 0), (600, 600), (0, 600)])
            paint(0xA98D70, [(0, 440), (600, 440), (600, 600), (0, 600)])
            leaf(0x4F7D4B, to: (320, 70), 60)
            leaf(0xC2A646, to: (130, 190), 50)
            leaf(0x4F7D4B, to: (470, 150), 60)
            paint(0xC57350, [(200, 325), (400, 325), (400, 370), (200, 370)])
            paint(0xB4623F, [(216, 370), (384, 370), (362, 510), (238, 510)])
        }
    }
}
