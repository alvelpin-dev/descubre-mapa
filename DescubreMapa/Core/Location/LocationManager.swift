import CoreLocation

/// GPS para ciclismo. Se crea en el hilo principal y recibe ahí los avisos.
final class LocationManager: NSObject, CLLocationManagerDelegate {
    var onLocations: (@MainActor ([CLLocation]) -> Void)?
    var onAuthorization: (@MainActor (CLAuthorizationStatus, _ isPrecise: Bool) -> Void)?

    private let manager = CLLocationManager()

    var lastKnown: CLLocation? { manager.location }

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .fitness
        manager.distanceFilter = 15
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        // Si iOS pausa el GPS en una parada no lo recupera solo.
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func start() {
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
    }

    func stop() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        let isPrecise = manager.accuracyAuthorization == .fullAccuracy
        MainActor.assumeIsolated { onAuthorization?(status, isPrecise) }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated { onLocations?(locations) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Los fallos puntuales de GPS se recuperan solos; la denegación llega por autorización.
    }
}
