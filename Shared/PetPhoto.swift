import SwiftUI
import UIKit

private struct PetPhotoKey: EnvironmentKey { static let defaultValue: UIImage? = nil }

extension EnvironmentValues {
    /// L'image de l'animal personnalisé. L'appli donne la grande, l'île la petite.
    var petPhoto: UIImage? {
        get { self[PetPhotoKey.self] }
        set { self[PetPhotoKey.self] = newValue }
    }
}
