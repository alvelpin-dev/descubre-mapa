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

    /// Posición reciente sin iniciar una salida; nil si no llega en unos 15 s.
    @MainActor
    func current() async -> CLLocation? {
        if let recent { return recent }
        manager.requestLocation()
        for _ in 0..<30 {
            try? await Task.sleep(for: .milliseconds(500))
            if Task.isCancelled { return nil }
            if let recent { return recent }
        }
        return nil
    }

    private var recent: CLLocation? {
        manager.location.flatMap {
            $0.timestamp.timeIntervalSinceNow > -60 && (0...200).contains($0.horizontalAccuracy) ? $0 : nil
        }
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
