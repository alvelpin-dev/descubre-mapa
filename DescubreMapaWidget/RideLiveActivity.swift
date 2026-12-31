import ActivityKit
import SwiftUI
import WidgetKit

@main
struct DescubreMapaWidgets: WidgetBundle {
    var body: some Widget {
        RideLiveActivity()
    }
}

struct RideLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RideActivityAttributes.self) { context in
            // Pantalla bloqueada
            VStack(spacing: 10) {
                HStack {
                    Metric(value: kilometers(context.state.distance), unit: "km")
                    VStack {
                        ElapsedTime(since: context.attributes.startedAt, alignment: .center)
                            .font(.title2.bold())
                        Text("tiempo").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    Metric(value: speed(context.state.speed), unit: "km/h")
                }
                RouteProgress(attributes: context.attributes, distance: context.state.distance)
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Metric(value: kilometers(context.state.distance), unit: "km")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Metric(value: speed(context.state.speed), unit: "km/h")
                }
                DynamicIslandExpandedRegion(.center) {
                    ElapsedTime(since: context.attributes.startedAt, alignment: .center)
                        .font(.title2.bold())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    RouteProgress(attributes: context.attributes, distance: context.state.distance)
                }
            } compactLeading: {
                Text("\(kilometers(context.state.distance)) km")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(.teal)
            } compactTrailing: {
                // El texto de tiempo ocupa todo el ancho si no se limita.
                ElapsedTime(since: context.attributes.startedAt, alignment: .trailing)
                    .font(.caption.bold())
                    .frame(maxWidth: 58)
            } minimal: {
                Image(systemName: "bicycle")
                    .foregroundStyle(.teal)
                    .accessibilityLabel("Salida en curso")
            }
        }
    }

    private func kilometers(_ meters: Double) -> String {
        (meters / 1000).formatted(.number.precision(.fractionLength(1)))
    }

    private func speed(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}

/// iOS lo hace avanzar solo, sin actualizaciones de la app.
private struct ElapsedTime: View {
    let since: Date
    let alignment: TextAlignment

    var body: some View {
        Text(since, style: .timer)
            .monospacedDigit()
            .multilineTextAlignment(alignment)
    }
}

private struct Metric: View {
    let value: String
    let unit: String

    var body: some View {
        VStack {
            Text(value).font(.title2.bold().monospacedDigit())
            Text(unit).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Destino y avance; vacío si se salió sin ruta.
private struct RouteProgress: View {
    let attributes: RideActivityAttributes
    let distance: Double

    var body: some View {
        if let destination = attributes.destination, let planned = attributes.plannedDistance, planned > 0 {
            VStack(alignment: .leading, spacing: 4) {
                Label(destination, systemImage: "flag.fill").font(.caption).lineLimit(1)
                ProgressView(value: min(distance / planned, 1)).tint(.teal)
            }
        }
    }
}
