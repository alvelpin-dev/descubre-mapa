import SwiftData
import SwiftUI

@main
struct DescubreMapaApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let container: ModelContainer?
    @State private var session: RideSession?

    init() {
        let container = try? ModelContainer(for: ExploredCell.self, RouteRecord.self, PointOfInterest.self)
        self.container = container
        _session = State(initialValue: container.map { RideSession(context: $0.mainContext) })
    }

    var body: some Scene {
        WindowGroup {
            if let session {
                MapExploreView(session: session)
            } else {
                ContentUnavailableView(
                    "No se pueden abrir tus datos",
                    systemImage: "exclamationmark.triangle",
                    description: Text("No se ha borrado nada. No elimines la app: actualízala."))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { session?.save() }
        }
    }
}
