import MapKit
import SwiftUI

/// `MKMapView` con el overlay de zonas exploradas.
struct ExploredMapView: UIViewRepresentable {
    let store: ExploredStore

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = true
        map.setUserTrackingMode(.follow, animated: false)
        map.addOverlay(context.coordinator.overlay, level: .aboveRoads)

        let button = MKUserTrackingButton(mapView: map)
        button.backgroundColor = .systemBackground
        button.layer.cornerRadius = 8
        button.translatesAutoresizingMaskIntoConstraints = false
        map.addSubview(button)
        NSLayoutConstraint.activate([
            button.trailingAnchor.constraint(equalTo: map.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            button.bottomAnchor.constraint(equalTo: map.safeAreaLayoutGuide.bottomAnchor, constant: -96),
        ])
        return map
    }

    // La telemetría no pasa por aquí: el overlay se invalida desde `ExploredStore`.
    func updateUIView(_ map: MKMapView, context: Context) {}

    final class Coordinator: NSObject, MKMapViewDelegate {
        let overlay = ExploredOverlay()
        private let renderer: ExploredOverlayRenderer

        init(store: ExploredStore) {
            renderer = ExploredOverlayRenderer(overlay: overlay, store: store)
            super.init()
            store.onChange = { [weak renderer = self.renderer] keys in
                guard let renderer else { return }
                guard let keys else {
                    renderer.setNeedsDisplay()
                    return
                }
                let size = Double(ExploredGrid.blockSize)
                for key in keys {
                    let origin = ExploredGrid.origin(ofBlock: key)
                    renderer.setNeedsDisplay(MKMapRect(x: origin.x, y: origin.y, width: size, height: size))
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            overlay === self.overlay ? renderer : MKOverlayRenderer(overlay: overlay)
        }
    }
}
