import Foundation
import CoreLocation
import CoreMotion

/// Location + Motion & Fitness. Starts and stops drives automatically.
@MainActor
final class Engine: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var location: CLLocation?
    @Published var current: Drive?
    @Published var drives: [Drive] = []
    @Published var zones: [SafeZone] = []
    @Published var sharing = true
    @Published var auth: CLAuthorizationStatus = .notDetermined

    private let lm = CLLocationManager()
    private let motion = CMMotionActivityManager()
    private var stopTimer: Timer?
    private var automotive = false

    var speedKmh: Double { max(0, (location?.speed ?? 0) * 3.6) }
    var inSafeZone: Bool {
        guard let l = location else { return false }
        return zones.contains { CLLocation(latitude: $0.lat, longitude: $0.lon).distance(from: l) <= $0.radius }
    }
    var isHidden: Bool { !sharing || inSafeZone }

    override init() {
        super.init()
        load()
        lm.delegate = self
        lm.desiredAccuracy = kCLLocationAccuracyBest
        lm.distanceFilter = 10
        lm.activityType = .automotiveNavigation
        lm.pausesLocationUpdatesAutomatically = false
        lm.allowsBackgroundLocationUpdates = true
        lm.showsBackgroundLocationIndicator = true
    }

    func start() {
        lm.requestWhenInUseAuthorization()
        lm.startUpdatingLocation()
        lm.startMonitoringSignificantLocationChanges()   // lets iOS relaunch the app after a force-quit
        startMotion()
    }

    // MARK: Location
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        Task { @MainActor in for l in locs { self.handle(l) } }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        let s = m.authorizationStatus
        Task { @MainActor in
            self.auth = s
            if s == .authorizedWhenInUse { self.lm.requestAlwaysAuthorization() }
        }
    }

    private func handle(_ loc: CLLocation) {
        guard loc.horizontalAccuracy >= 0, loc.horizontalAccuracy < 65 else { return }
        let prev = location
        location = loc
        // Fallback when Motion & Fitness is unavailable or denied: use GPS speed (> ~25 km/h).
        if current == nil, loc.speed > 7, automotive || !CMMotionActivityManager.isActivityAvailable() {
            beginDrive()
        }
        guard var d = current else { return }
        if let p = prev {
            let step = loc.distance(from: p)
            if step > 3 && step < 1000 { d.distance += step }
        }
        d.topSpeed = max(d.topSpeed, max(0, loc.speed) * 3.6)
        if d.route.count < 800 {
            d.route.append(Coord(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude))
        }
        current = d
    }

    // MARK: Motion & Fitness
    private func startMotion() {
        guard CMMotionActivityManager.isActivityAvailable() else { return }
        motion.startActivityUpdates(to: .main) { [weak self] a in
            guard let a else { return }
            Task { @MainActor in self?.onActivity(a) }
        }
    }

    private func onActivity(_ a: CMMotionActivity) {
        guard a.confidence != .low else { return }
        if a.automotive {
            automotive = true
            stopTimer?.invalidate(); stopTimer = nil
            if current == nil { beginDrive() }
        } else if a.stationary || a.walking || a.running || a.cycling {
            automotive = false
            // Wait 3 minutes so traffic lights and short stops don't split a drive.
            if current != nil && stopTimer == nil {
                stopTimer = Timer.scheduledTimer(withTimeInterval: 180, repeats: false) { [weak self] _ in
                    Task { @MainActor in self?.endDrive() }
                }
            }
        }
    }

    // MARK: Drives
    private func beginDrive() {
        var d = Drive(start: Date())
        if let c = location?.coordinate { d.route = [Coord(lat: c.latitude, lon: c.longitude)] }
        current = d
    }

    func endDrive() {
        stopTimer?.invalidate(); stopTimer = nil
        guard var d = current else { return }
        current = nil
        d.end = Date()
        if d.distance > 300 { drives.insert(d, at: 0); save() }
    }

    func deleteDrives(at o: IndexSet) { drives.remove(atOffsets: o); save() }

    // MARK: Safe Zones
    func addZone(_ name: String, radius: Double) {
        guard let l = location else { return }
        zones.append(SafeZone(name: name.isEmpty ? "Zone \(zones.count + 1)" : name,
                              lat: l.coordinate.latitude, lon: l.coordinate.longitude, radius: radius))
        save()
    }
    func deleteZones(at o: IndexSet) { zones.remove(atOffsets: o); save() }

    // MARK: Persistence (on device)
    private func save() {
        if let a = try? JSONEncoder().encode(drives) { UserDefaults.standard.set(a, forKey: "drives") }
        if let b = try? JSONEncoder().encode(zones) { UserDefaults.standard.set(b, forKey: "zones") }
    }
    private func load() {
        if let a = UserDefaults.standard.data(forKey: "drives"),
           let v = try? JSONDecoder().decode([Drive].self, from: a) { drives = v }
        if let b = UserDefaults.standard.data(forKey: "zones"),
           let v = try? JSONDecoder().decode([SafeZone].self, from: b) { zones = v }
    }
}
