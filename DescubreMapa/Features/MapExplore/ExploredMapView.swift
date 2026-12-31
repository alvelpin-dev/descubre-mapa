import MapKit
import SwiftUI

final class PlaceAnnotation: NSObject, MKAnnotation {
    let place: Place
    let coordinate: CLLocationCoordinate2D
    var title: String? { place.name }

    init(place: Place) {
        self.place = place
        coordinate = place.coordinate
    }
}

/// `MKMapView` con el overlay de zonas exploradas y los sitios encontrados.
struct ExploredMapView: UIViewRepresentable {
    let store: ExploredStore
    let finder: PlaceFinder
    // Como valores, para que SwiftUI llame a `updateUIView` cuando cambien.
    let places: [Place]
    let selected: Place?

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store, finder: finder)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        context.coordinator.map = map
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
            button.bottomAnchor.constraint(equalTo: map.safeAreaLayoutGuide.bottomAnchor, constant: -120),
        ])
        return map
    }

    // La telemetría no pasa por aquí: el overlay se invalida desde `ExploredStore`.
    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.show(places)
        if selected == nil {
            for case let annotation as PlaceAnnotation in map.selectedAnnotations {
                map.deselectAnnotation(annotation, animated: true)
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate {
        let overlay = ExploredOverlay()
        weak var map: MKMapView?
        private let store: ExploredStore
        private let finder: PlaceFinder
        private let renderer: ExploredOverlayRenderer
        private var shown: [Place] = []

        init(store: ExploredStore, finder: PlaceFinder) {
            self.store = store
            self.finder = finder
            renderer = ExploredOverlayRenderer(overlay: overlay, store: store)
            super.init()
            store.onChange = { [weak self] keys in self?.redraw(keys) }
        }

        func show(_ places: [Place]) {
            guard places != shown, let map else { return }
            shown = places
            map.removeAnnotations(map.annotations.filter { $0 is PlaceAnnotation })
            map.addAnnotations(places.map(PlaceAnnotation.init))
        }

        private func redraw(_ keys: Set<Int>?) {
            if let keys {
                let size = Double(ExploredGrid.blockSize)
                for key in keys {
                    let origin = ExploredGrid.origin(ofBlock: key)
                    renderer.setNeedsDisplay(MKMapRect(x: origin.x, y: origin.y, width: size, height: size))
                }
            } else {
                renderer.setNeedsDisplay()
            }
            // Un sitio puede pasar a explorado en plena salida.
            guard let map else { return }
            for case let annotation as PlaceAnnotation in map.annotations {
                (map.view(for: annotation) as? MKMarkerAnnotationView)?.markerTintColor = tint(annotation.place)
            }
        }

        private func tint(_ place: Place) -> UIColor {
            store.isExplored(place.coordinate) ? .systemTeal : .systemOrange
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            overlay === self.overlay ? renderer : MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let annotation = annotation as? PlaceAnnotation else { return nil }
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: "place") as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: "place")
            view.annotation = annotation
            view.glyphImage = UIImage(systemName: annotation.place.filter.symbol)
            view.markerTintColor = tint(annotation.place)
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect annotation: MKAnnotation) {
            if let annotation = annotation as? PlaceAnnotation { finder.selected = annotation.place }
        }

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            finder.region = mapView.region
        }
    }
}
