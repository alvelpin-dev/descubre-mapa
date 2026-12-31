import CoreLocation
import MapKit
import Observation
import SwiftData

/// Datos en vivo, separados del mapa para que cada punto GPS no lo repinte entero.
@Observable
final class RideTelemetry {
    var distance = 0.0          // metros
    var speed = 0.0             // km/h
    var startedAt: Date?
    var lastFix: Date?
}

@MainActor
@Observable
final class RideSession {
    let telemetry = RideTelemetry()
    let store = ExploredStore()

    private(set) var isRecording = false
    private(set) var isShowingTestData = false
    private(set) var authorization = CLAuthorizationStatus.notDetermined
    private(set) var isPrecise = true
    private(set) var errorMessage: String?
    /// false si no se pudo leer lo guardado: grabar entonces lo sobrescribiría.
    private(set) var canRecord = true

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let location = LocationManager()
    @ObservationIgnored private let activity = RideActivity()
    @ObservationIgnored private var cells: [Int: ExploredCell] = [:]
    @ObservationIgnored private var dirtyKeys: Set<Int> = []
    @ObservationIgnored private var ride: RouteRecord?
    @ObservationIgnored private var track = Data()
    @ObservationIgnored private var movingTime: TimeInterval = 0
    @ObservationIgnored private var lastLocation: CLLocation?
    @ObservationIgnored private var lastSave = Date()

    var isDenied: Bool { authorization == .denied || authorization == .restricted }

    init(context: ModelContext) {
        self.context = context
        load()
        activity.removeLeftovers()
        location.onLocations = { [weak self] locations in
            locations.forEach { self?.handle($0) }
        }
        location.onAuthorization = { [weak self] status, isPrecise in
            self?.authorization = status
            self?.isPrecise = isPrecise
        }
        location.requestPermission()
    }

    func start(on route: RouteSuggestion? = nil) {
        guard canRecord, !isRecording else { return }
        guard authorization == .authorizedWhenInUse || authorization == .authorizedAlways else {
            location.requestPermission()
            return
        }
        let now = Date()
        let newRide = RouteRecord(startedAt: now)
        context.insert(newRide)
        newRide.destination = (route?.place).map(destination)
        ride = newRide
        track = Data()
        movingTime = 0
        lastLocation = nil
        telemetry.distance = 0
        telemetry.speed = 0
        telemetry.lastFix = nil
        telemetry.startedAt = now
        isRecording = true
        location.start()
        activity.start(at: now, destination: route?.place.name, plannedDistance: route?.roundTrip)
    }

    func stop() {
        guard isRecording else { return }
        location.stop()
        activity.end()
        isRecording = false
        ride?.endedAt = Date()
        save()
        ride = nil
    }

    func save() {
        guard canRecord else { return }
        if let ride {
            ride.distance = telemetry.distance
            ride.movingTime = movingTime
            ride.track = track
        }
        for key in dirtyKeys {
            guard let mask = store.data(forBlock: key) else { continue }
            if let cell = cells[key] {
                cell.mask = mask
            } else {
                let cell = ExploredCell(key: key, mask: mask)
                context.insert(cell)
                cells[key] = cell
            }
        }
        do {
            try context.save()
            dirtyKeys.removeAll()
            errorMessage = nil
        } catch {
            errorMessage = "No se pudo guardar: \(error.localizedDescription)"
        }
        lastSave = Date()
    }

    /// Enseña 5.000 km inventados sin tocar ni guardar lo real.
    func toggleTestData() {
        isShowingTestData.toggle()
        guard isShowingTestData else {
            store.showTest(nil)
            return
        }
        let center = location.lastKnown?.coordinate
            ?? CLLocationCoordinate2D(latitude: 40.4168, longitude: -3.7038)
        let point = MKMapPoint(center)
        store.showTest(.synthetic(km: 5000, centerX: point.x, centerY: point.y,
                                  pointsPerMeter: MKMapPointsPerMeterAtLatitude(center.latitude)))
    }

    func currentLocation() async -> CLLocation? {
        await location.current()
    }

    /// km/h según las salidas guardadas; nil sin historial suficiente.
    func averageSpeed() -> Double? {
        let rides = (try? context.fetch(FetchDescriptor<RouteRecord>())) ?? []
        return DestinationPlanner.averageSpeed(of: rides.map { ($0.distance, $0.movingTime) })
    }

    private func destination(for place: Place) -> PointOfInterest {
        let key = place.id
        let saved = FetchDescriptor<PointOfInterest>(predicate: #Predicate { $0.key == key })
        if let existing = try? context.fetch(saved).first { return existing }
        let point = PointOfInterest(key: key, name: place.name, category: place.kind,
                                    latitude: place.latitude, longitude: place.longitude)
        context.insert(point)
        return point
    }

    func distance(to place: Place) -> CLLocationDistance? {
        location.lastKnown?.distance(from: CLLocation(latitude: place.latitude, longitude: place.longitude))
    }

    private func load() {
        do {
            var grid = ExploredGrid()
            for cell in try context.fetch(FetchDescriptor<ExploredCell>()) {
                cells[cell.key] = cell
                if let mask = BlockMask(data: cell.mask) { grid.insert(mask, forKey: cell.key) }
            }
            store.replace(with: grid)

            // Cierra las salidas que quedaron a medias porque se cerró la app.
            let open = FetchDescriptor<RouteRecord>(predicate: #Predicate { $0.endedAt == nil })
            for ride in try context.fetch(open) {
                ride.endedAt = ride.startedAt.addingTimeInterval(ride.movingTime)
            }
            try context.save()
        } catch {
            canRecord = false
            errorMessage = "No se pudo leer lo guardado: \(error.localizedDescription)"
        }
    }

    private func handle(_ fix: CLLocation) {
        // Un punto impreciso pintaría para siempre una zona por la que no se ha pasado.
        guard isRecording, let ride,
              fix.horizontalAccuracy >= 0, fix.horizontalAccuracy <= 50,
              fix.timestamp >= ride.startedAt else { return }

        if let last = lastLocation {
            let meters = fix.distance(from: last)
            let seconds = fix.timestamp.timeIntervalSince(last.timestamp)
            telemetry.distance += meters
            // Sin tope de segundos: un hueco del GPS sumaría metros sin tiempo e inflaría la media.
            if seconds > 0, meters / seconds > 0.8 { movingTime += seconds }
        }
        lastLocation = fix
        telemetry.speed = max(0, fix.speed) * 3.6
        telemetry.lastFix = Date()
        activity.update(distance: telemetry.distance, speed: telemetry.speed)

        let coordinate = fix.coordinate
        append(Float32(coordinate.latitude).bitPattern)
        append(Float32(coordinate.longitude).bitPattern)
        append(UInt32(fix.timestamp.timeIntervalSince(ride.startedAt)))

        let point = MKMapPoint(coordinate)
        dirtyKeys.formUnion(store.mark(x: point.x, y: point.y))

        if Date().timeIntervalSince(lastSave) > 30 { save() }
    }

    private func append(_ value: UInt32) {
        withUnsafeBytes(of: value.littleEndian) { track.append(contentsOf: $0) }
    }
}
