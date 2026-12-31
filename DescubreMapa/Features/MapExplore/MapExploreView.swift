import SwiftUI

struct MapExploreView: View {
    let session: RideSession
    @Environment(\.openURL) private var openURL

    var body: some View {
        ExploredMapView(store: session.store)
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    if session.isRecording { TelemetryPanel(telemetry: session.telemetry) }
                    if session.isShowingTestData { FrameRateLabel() }
                    warnings
                }
                .padding(.horizontal)
            }
            .overlay(alignment: .bottom) { controls }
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
