import SwiftUI

struct RoutePlannerSheet: View {
    @Bindable var planner: RoutePlanner
    let session: RideSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Planificar salida").font(.title2.bold())
                request
                if planner.isPlanning {
                    HStack {
                        ProgressView()
                        Text("Buscando rutas nuevas…")
                        Spacer()
                        Button("Cancelar") { planner.cancel() }
                    }
                } else {
                    Button {
                        planner.plan(with: session)
                    } label: {
                        Text("Buscar rutas").font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(.teal)
                }
                ForEach(planner.suggestions) { suggestion in
                    Button {
                        planner.selected = suggestion
                        dismiss()
                    } label: {
                        RouteCard(suggestion: suggestion)
                    }
                    .buttonStyle(.plain)
                }
                if let message = planner.message {
                    Text(message).font(.callout).foregroundStyle(.secondary)
                }
            }
            .padding(24)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear { planner.loadPace(from: session) }
        .onDisappear { planner.cancel() }
    }

    private var request: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Medir en", selection: $planner.unit) {
                ForEach(RoutePlanner.Unit.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if planner.unit == .kilometers {
                Text("\(Int(planner.kilometers)) km, ida y vuelta").font(.headline.monospacedDigit())
                Slider(value: $planner.kilometers, in: 5...120, step: 5) { Text("Kilómetros") }
                    .accessibilityValue("\(Int(planner.kilometers)) kilómetros")
            } else {
                Text("\(Int(planner.minutes)) min, ida y vuelta").font(.headline.monospacedDigit())
                Slider(value: $planner.minutes, in: 20...360, step: 10) { Text("Minutos") }
                    .accessibilityValue("\(Int(planner.minutes)) minutos")
            }

            Picker("Ritmo", selection: $planner.pace) {
                ForEach(planner.paces) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            Text("A \(Int(planner.speed.rounded())) km/h: unos \(Int((planner.roundTrip / 2000).rounded())) km de ida y \(Int((planner.roundTrip / 1000).rounded())) km en total, ~\(Int((planner.roundTrip / 1000 / planner.speed * 60).rounded())) min")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .disabled(planner.isPlanning)
    }
}

private struct RouteCard: View {
    let suggestion: RouteSuggestion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(suggestion.place.name, systemImage: suggestion.place.filter.symbol).font(.headline)
            Text(suggestion.place.kind).font(.subheadline).foregroundStyle(.secondary)
            Text(suggestion.summary).font(.callout.bold().monospacedDigit())
            HStack {
                Text("A \(Int(suggestion.speed.rounded())) km/h")
                Spacer()
                Text("\(suggestion.newFraction.formatted(.percent.precision(.fractionLength(0)))) nuevo")
                    .bold()
                    .foregroundStyle(.teal)
            }
            .font(.callout.monospacedDigit())
            if suggestion.isWalking {
                Label("Camino a pie: revisa que se pueda ir en bici", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
