import MapKit
import SwiftUI

struct PlaceDetailSheet: View {
    let place: Place
    let isExplored: Bool
    let distance: CLLocationDistance?
    @State private var scene: MKLookAroundScene?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(place.name).font(.title2.bold())
                Label(place.kind, systemImage: place.filter.symbol)
                    .foregroundStyle(.secondary)
                Label(isExplored ? "Explorado" : "Sin explorar",
                      systemImage: isExplored ? "checkmark.circle.fill" : "circle.dashed")
                    .foregroundStyle(isExplored ? .teal : .orange)
                if let distance {
                    Label("A \(MKDistanceFormatter().string(fromDistance: distance)) en línea recta",
                          systemImage: "location")
                }
                if let scene {
                    LookAroundPreview(initialScene: scene)
                        .frame(height: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task {
            // Sin imágenes o sin red, la ficha se queda sin vista previa.
            scene = try? await MKLookAroundSceneRequest(coordinate: place.coordinate).scene
        }
    }
}
