import Foundation
import CoreLocation

/// Convoy sharing. Ships with a DEMO implementation only.
/// To share between real phones, replace the TODOs with a backend
/// (Firebase Firestore, Supabase Realtime, CloudKit, or your own WebSocket server).
@MainActor
final class ConvoyService: ObservableObject {
    @Published var code = UserDefaults.standard.string(forKey: "convoyCode") ?? ""
    @Published var friends: [Friend] = []
    @Published var demo = false {
        didSet { if demo { startDemo() } else { stopDemo() } }
    }

    private var center: CLLocationCoordinate2D?
    private var timer: Timer?
    private var phase = 0.0

    func join(_ raw: String) {
        code = String(raw.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(12))
        UserDefaults.standard.set(code, forKey: "convoyCode")
        // TODO: subscribe to the backend channel named `code`, fill `friends` from it.
    }

    func publish(location: CLLocation?, hidden: Bool) {
        center = location?.coordinate
        // TODO: send name/car/icon from UserDefaults plus
        //       (hidden ? nil : coordinate + speed) to the backend channel `code`.
    }

    private func startDemo() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickDemo() }
        }
    }
    private func stopDemo() { timer?.invalidate(); timer = nil; friends = [] }

    private func tickDemo() {
        guard let c = center else { return }
        phase += 0.03
        let specs: [(String, String, String, Double, Double)] = [
            ("Mia", "Red MX-5", "🏎️", 900, 0), ("Jay", "Grey Hilux", "🛻", 1500, 2.1), ("Sam", "Black Golf", "🚗", 600, 4.2)]
        friends = specs.map { s in
            let a = phase + s.4
            let co = CLLocationCoordinate2D(
                latitude: c.latitude + cos(a) * s.3 / 111_000,
                longitude: c.longitude + sin(a) * s.3 / (111_000 * cos(c.latitude * .pi / 180)))
            return Friend(id: s.0, name: s.0, car: s.1, icon: s.2, coordinate: co, speedKmh: 45)
        }
    }
}
