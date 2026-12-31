import SwiftUI

/// Contador orientativo: cuenta los fotogramas del hilo principal.
struct FrameRateLabel: View {
    @State private var counter = FrameCounter()

    var body: some View {
        Text("\(counter.fps) FPS · datos de prueba")
            .font(.callout.monospacedDigit())
            .padding(10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .onAppear { counter.start() }
            .onDisappear { counter.stop() }
    }
}

@Observable
private final class FrameCounter: NSObject {
    private(set) var fps = 0
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var frames = 0
    @ObservationIgnored private var since: CFTimeInterval = 0

    func start() {
        stop()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        frames = 0
        since = 0
    }

    @objc private func tick(_ link: CADisplayLink) {
        if since == 0 { since = link.timestamp }
        frames += 1
        let elapsed = link.timestamp - since
        if elapsed >= 1 {
            fps = Int((Double(frames - 1) / elapsed).rounded())
            frames = 1
            since = link.timestamp
        }
    }
}
