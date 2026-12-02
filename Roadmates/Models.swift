import Foundation
import CoreLocation

struct Coord: Codable { var lat: Double; var lon: Double }

struct Drive: Identifiable, Codable {
    var id = UUID()
    var start: Date
    var end: Date?
    var distance: Double = 0      // metres
    var topSpeed: Double = 0      // km/h
    var route: [Coord] = []
}

struct SafeZone: Identifiable, Codable {
    var id = UUID()
    var name: String
    var lat: Double
    var lon: Double
    var radius: Double
}

struct Friend: Identifiable {
    let id: String
    var name: String
    var car: String
    var icon: String
    var coordinate: CLLocationCoordinate2D?   // nil = hidden / not sharing
    var speedKmh: Double
}

func km(_ m: Double) -> String {
    m < 1000 ? "\(Int(m)) m" : String(format: "%.1f km", m / 1000)
}
