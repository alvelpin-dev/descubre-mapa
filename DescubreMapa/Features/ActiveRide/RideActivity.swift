import ActivityKit
import Foundation

/// Actividad en vivo de la salida. Si no se puede mostrar, la salida se graba igual.
@MainActor
final class RideActivity {
    private var activity: Activity<RideActivityAttributes>?
    private var sent = RideActivityAttributes.ContentState()
    private var stopTimer: Task<Void, Never>?

    /// Retira las tarjetas que quedaron de una salida interrumpida.
    func removeLeftovers() {
        let old = Activity<RideActivityAttributes>.activities
        Task {
            for activity in old { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    func start(at date: Date, destination: String?, plannedDistance: Double?) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        sent = .init()
        activity = try? Activity.request(
            attributes: RideActivityAttributes(startedAt: date, destination: destination,
                                               plannedDistance: plannedDistance),
            content: ActivityContent(state: sent, staleDate: nil))
    }

    /// Envía cada 100 m, al arrancar tras una parada y al pararse.
    func update(distance: Double, speed: Double) {
        guard activity != nil else { return }
        if distance - sent.distance >= 100 || sent.speed == 0 && speed > 0 {
            send(.init(distance: distance, speed: speed))
        }
        // Parado no llegan más puntos del GPS: a los 15 s se da por detenido.
        stopTimer?.cancel()
        stopTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled else { return }
            self?.send(.init(distance: distance, speed: 0))
        }
    }

    func end() {
        stopTimer?.cancel()
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    private func send(_ state: RideActivityAttributes.ContentState) {
        guard let activity, state != sent else { return }
        sent = state
        Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
    }
}
