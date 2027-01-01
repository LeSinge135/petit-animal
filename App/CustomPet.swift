import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// L'image choisie par la personne. Elle reste dans l'appli.
@MainActor
final class CustomPet: ObservableObject {
    static let shared = CustomPet()

    @Published private(set) var image: UIImage?

    private let file = URL.documentsDirectory.appending(path: "perso.png")

    private init() { image = (try? Data(contentsOf: file)).flatMap(UIImage.init) }

    func save(_ image: UIImage) throws {
        guard let png = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: file, options: .atomic)
        UserDefaults.standard.set(Self.mini(image), forKey: "persoMini")
        self.image = image
    }

    nonisolated static func prepare(_ data: Data) throws -> UIImage {
        guard let source = UIImage(data: data), let small = resized(source, to: 1000).cgImage else { throw CocoaError(.fileReadCorruptFile) }
        return resized(UIImage(cgImage: try Cutout.make(from: small)), to: 600)
    }

    /// Redessine l'image dans le bon sens, avec son plus grand côté à `side` pixels au plus.
    nonisolated static func resized(_ image: UIImage, to side: CGFloat) -> UIImage {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let ratio = min(1, side / max(pixels.width, pixels.height, 1))
        let size = CGSize(width: max(1, (pixels.width * ratio).rounded()), height: max(1, (pixels.height * ratio).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }

    /// iOS limite une activité en direct à 4 Ko : on cherche la plus grande version qui tient.
    nonisolated static func mini(_ image: UIImage) -> Data? {
        for side in [96, 84, 72, 60, 48, 36, 28] as [CGFloat] {
            guard let cg = resized(image, to: side).cgImage else { continue }
            for type in [UTType.heic, .png] {
                let data = NSMutableData()
                guard let target = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else { continue }
                CGImageDestinationAddImage(target, cg, [kCGImageDestinationLossyCompressionQuality: 0.55] as CFDictionary)
                if CGImageDestinationFinalize(target), data.length <= 2200 { return data as Data }
            }
        }
        return nil
    }

    #if DEBUG
    func useSample() {
        let sample = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 400)).image { _ in
            ("🐶" as NSString).draw(at: .zero, withAttributes: [.font: UIFont.systemFont(ofSize: 330)])
        }
        try? save(sample)
    }
    #endif
}

/// Choisir une image, voir le détourage, puis adopter.
struct CustomPetView: View {
    var close: () -> Void

    @AppStorage("coins") private var coins = 0
    @ObservedObject private var custom = CustomPet.shared
    @State private var picked: PhotosPickerItem?
    @State private var draft: UIImage?
    @State private var busy = false
    @State private var browsing = false
    @State private var problem: String?

    private let item = ShopItem.species(.perso)
    private let pink = Color(red: 0.93, green: 0.33, blue: 0.49)
    private var shown: UIImage? { draft ?? custom.image }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Ton animal").font(.system(.title, design: .rounded).bold())
                Spacer()
                Button("Fermer", action: close)
            }
            Spacer()
            if busy {
                ProgressView("Détourage…").controlSize(.large)
            } else {
                PetView(look: PetLook(species: .perso), mood: .happy, size: 240).environment(\.petPhoto, shown)
            }
            Spacer()
            if let problem { Text(problem).font(.subheadline).multilineTextAlignment(.center) }
            Text("Choisis une image avec un sujet bien visible. Elle est détourée sur ton iPhone et n'est envoyée nulle part.")
                .font(.footnote).multilineTextAlignment(.center)
            HStack(spacing: 12) {
                PhotosPicker(selection: $picked, matching: .images) { Label("Photos", systemImage: "photo").frame(maxWidth: .infinity) }
                Button { browsing = true } label: { Label("Fichiers", systemImage: "folder").frame(maxWidth: .infinity) }
            }
            .buttonStyle(.bordered)
            Button(action: adopt) {
                Group {
                    if item.isOwned { Text("Utiliser cette image") } else {
                        Text(item.isHalfPrice ? "Le reprendre pour " : "L'adopter pour ") + coinText(item.price, color: Color(red: 1, green: 0.88, blue: 0.45))
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(busy || shown == nil || (!item.isOwned && coins < item.price))
            if !item.isOwned, coins < item.price {
                Text("Il te manque \(item.price - coins) pièces. Tu peux déjà essayer une image.").font(.footnote)
            }
        }
        .font(.headline)
        .controlSize(.large)
        .tint(pink)
        .padding(24)
        .environment(\.colorScheme, .light)
        .background(Color(red: 0.95, green: 0.94, blue: 1.0).ignoresSafeArea())
        .onChange(of: picked) { _, new in
            guard let new else { return }
            Task { await cut { try await new.loadTransferable(type: Data.self) } }
        }
        .fileImporter(isPresented: $browsing, allowedContentTypes: [.image]) { result in
            guard let url = try? result.get() else { return }
            Task {
                await cut {
                    let allowed = url.startAccessingSecurityScopedResource()
                    defer { if allowed { url.stopAccessingSecurityScopedResource() } }
                    return try Data(contentsOf: url)
                }
            }
        }
    }

    private func cut(_ load: () async throws -> Data?) async {
        busy = true
        problem = nil
        defer { busy = false }
        do {
            guard let data = try await load() else { throw CocoaError(.fileReadUnknown) }
            draft = try await Task.detached(priority: .userInitiated) { try CustomPet.prepare(data) }.value
        } catch Cutout.Failure.noSubject {
            problem = "Je ne trouve pas de sujet sur cette image. Essaie avec un fond plus simple."
        } catch {
            problem = "Cette image n'a pas pu être détourée. Essaie avec une autre."
        }
    }

    private func adopt() {
        guard let shown else { return }
        do {
            if draft != nil { try custom.save(shown) }
            if item.isOwned { item.wear() } else if !item.buy() { return }
            Effects.win()
            close()
        } catch {
            problem = "L'image n'a pas pu être enregistrée. Aucune pièce n'a été dépensée."
        }
    }
}
