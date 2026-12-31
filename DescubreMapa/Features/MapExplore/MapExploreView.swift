import SwiftUI

struct MapExploreView: View {
    let session: RideSession
    @State private var finder = PlaceFinder()
    @Environment(\.openURL) private var openURL

    var body: some View {
        ExploredMapView(store: session.store, finder: finder,
                        places: finder.places, selected: finder.selected)
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    if session.isRecording { TelemetryPanel(telemetry: session.telemetry) }
                    search
                    if session.isShowingTestData { FrameRateLabel() }
                    warnings
                }
                .padding(.horizontal)
            }
            .overlay(alignment: .bottom) { controls }
            .onChange(of: finder.filter) { finder.filterChanged() }
            .sheet(item: $finder.selected) { place in
                PlaceDetailSheet(place: place,
                                 isExplored: session.store.isExplored(place.coordinate),
                                 distance: session.distance(to: place))
            }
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
            Button {
                session.isRecording ? session.stop() : session.start()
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
