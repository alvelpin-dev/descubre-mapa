import SwiftUI

/// Kilómetros, tiempo y velocidad de la salida en curso.
struct TelemetryPanel: View {
    let telemetry: RideTelemetry

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let elapsed = telemetry.startedAt.map { max(0, timeline.date.timeIntervalSince($0)) } ?? 0
            // Parado no llegan puntos nuevos: la velocidad vuelve a cero.
            let isFresh = telemetry.lastFix.map { timeline.date.timeIntervalSince($0) < 15 } ?? false

            HStack {
                value((telemetry.distance / 1000).formatted(.number.precision(.fractionLength(2))), "km")
                value(Duration.seconds(elapsed).formatted(.time(pattern: .hourMinuteSecond)), "tiempo")
                value((isFresh ? telemetry.speed : 0).formatted(.number.precision(.fractionLength(1))), "km/h")
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func value(_ text: String, _ unit: String) -> some View {
        VStack {
            Text(text).font(.title2.bold().monospacedDigit())
            Text(unit).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
