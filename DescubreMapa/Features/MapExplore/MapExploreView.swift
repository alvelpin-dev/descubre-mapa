import SwiftUI

struct MapExploreView: View {
    let session: RideSession
    @State private var finder = PlaceFinder()
    @State private var planner = RoutePlanner()
    @State private var isPlannerOpen = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        ExploredMapView(store: session.store, finder: finder,
                        places: places, selected: finder.selected,
                        route: planner.selected?.polyline)
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    if session.isRecording { TelemetryPanel(telemetry: session.telemetry) }
                    if let route = planner.selected { chosen(route) }
                    search
                    if session.isShowingTestData { FrameRateLabel() }
                    warnings
                }
                .padding(.horizontal)
            }
            .overlay(alignment: .bottom) { controls }
            .onChange(of: finder.filter) { finder.filterChanged() }
            .sheet(isPresented: $isPlannerOpen) {
                RoutePlannerSheet(planner: planner, session: session)
            }
            .sheet(item: $finder.selected) { place in
                PlaceDetailSheet(place: place,
                                 isExplored: session.store.isExplored(place.coordinate),
                                 distance: session.distance(to: place))
            }
    }

    /// Los sitios buscados y, si hay ruta, su destino.
    private var places: [Place] {
        guard let destination = planner.selected?.place, !finder.places.contains(where: { $0.id == destination.id })
        else { return finder.places }
        return finder.places + [destination]
    }

    private func chosen(_ route: RouteSuggestion) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Label(route.place.name, systemImage: "flag.fill").lineLimit(1)
                Text(route.summary).font(.footnote.bold().monospacedDigit())
            }
            Spacer()
            Button("Quitar") { planner.selected = nil }
        }
        .font(.callout)
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    private var search: some View {
        VStack(spacing: 8) {
            Picker("Tipo de sitio", selection: $finder.filter) {
                ForEach(POIFilter.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))

            Button {
                finder.search()
            } label: {
                Label(finder.isSearching ? "Buscando…" : "Buscar en esta zona", systemImage: "magnifyingglass")
            }
            .buttonStyle(.bordered)
            .background(.regularMaterial, in: Capsule())
            .buttonBorderShape(.capsule)
            .disabled(finder.isSearching)

            if let message = finder.message { warning(message) }
        }
    }

    @ViewBuilder private var warnings: some View {
        if session.isDenied {
            warning("Sin permiso de ubicación no se puede pintar el mapa.")
            Button("Abrir Ajustes") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
        } else if !session.isPrecise {
            warning("Activa «Ubicación precisa» en Ajustes para pintar el mapa.")
        }
        if let message = session.errorMessage { warning(message) }
    }

    private func warning(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .padding(10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if !session.isRecording {
                Button {
                    isPlannerOpen = true
                } label: {
                    Label("Planificar salida", systemImage: "map").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
            Button {
                if session.isRecording {
                    session.stop()
                    planner.selected = nil
                } else {
                    session.start(on: planner.selected)
                }
            } label: {
                Text(session.isRecording ? "Terminar salida" : "Iniciar salida")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(session.isRecording ? .red : .teal)
            .disabled(!session.canRecord)

            Button(session.isShowingTestData ? "Salir de la prueba" : "Probar con 5.000 km") {
                session.toggleTestData()
            }
            .buttonStyle(.bordered)
            .background(.regularMaterial, in: Capsule())
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
}
