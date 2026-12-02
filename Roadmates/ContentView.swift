import SwiftUI
import MapKit

struct ContentView: View {
    var body: some View {
        TabView {
            MapTab().tabItem { Label("Map", systemImage: "map.fill") }
            ConvoyTab().tabItem { Label("Convoy", systemImage: "car.2.fill") }
            DrivesTab().tabItem { Label("Drives", systemImage: "road.lanes") }
            ZonesTab().tabItem { Label("Safe Zones", systemImage: "shield.fill") }
        }
        .tint(.orange)
    }
}

struct MapTab: View {
    @EnvironmentObject var e: Engine
    @EnvironmentObject var c: ConvoyService
    @State private var cam: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        Map(position: $cam) {
            UserAnnotation()
            ForEach(e.zones) { z in
                MapCircle(center: CLLocationCoordinate2D(latitude: z.lat, longitude: z.lon), radius: z.radius)
                    .foregroundStyle(.gray.opacity(0.25))
            }
            ForEach(c.friends) { f in
                if let co = f.coordinate {
                    Annotation(f.name, coordinate: co) {
                        Text(f.icon).font(.title2).padding(8).background(.thinMaterial, in: Circle())
                    }
                }
            }
        }
        .mapControls { MapUserLocationButton(); MapCompass() }
        .overlay(alignment: .top) { statusBar }
        .safeAreaInset(edge: .bottom) { friendSheet }
        .onChange(of: e.location) { _, new in c.publish(location: new, hidden: e.isHidden) }
    }

    private var statusBar: some View {
        VStack(spacing: 4) {
            HStack {
                if let d = e.current {
                    Label("Driving · \(km(d.distance))", systemImage: "car.fill").font(.subheadline.bold())
                    Text("\(Int(e.speedKmh)) km/h").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                } else {
                    Label("Not driving", systemImage: "pause.circle").font(.subheadline.bold())
                }
                Spacer()
                Toggle("Sharing", isOn: $e.sharing).labelsHidden().tint(.orange)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
            if e.inSafeZone { Text("In a Safe Zone. You’re hidden from your convoy.").font(.caption).foregroundStyle(.secondary) }
            if e.auth == .denied { Text("Location is off. Enable it in Settings.").font(.caption).foregroundStyle(.red) }
        }
        .padding(.horizontal)
    }

    private var friendSheet: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(c.code.isEmpty ? "Convoy" : "Convoy \(c.code)").font(.headline)
            if c.friends.isEmpty {
                Text("Nobody here yet. Join a convoy or turn on demo drivers in the Convoy tab.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    ForEach(c.friends) { f in
                        HStack(spacing: 12) {
                            Text(f.icon).font(.title2)
                            VStack(alignment: .leading) {
                                Text(f.name).bold()
                                Text("\(f.car) · \(distance(f))").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(f.speedKmh > 3 ? "\(Int(f.speedKmh)) km/h" : "parked").font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 4)
                    }
                }.frame(maxHeight: 150)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 10).padding(.bottom, 4)
    }

    private func distance(_ f: Friend) -> String {
        guard let co = f.coordinate, let me = e.location else { return "hidden" }
        return km(CLLocation(latitude: co.latitude, longitude: co.longitude).distance(from: me))
    }
}

struct ConvoyTab: View {
    @EnvironmentObject var c: ConvoyService
    @AppStorage("name") private var name = ""
    @AppStorage("car") private var car = ""
    @AppStorage("icon") private var icon = "🚗"
    @State private var code = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("My car") {
                    TextField("Your name", text: $name)
                    TextField("Car, e.g. Blue WRX", text: $car)
                    Picker("Icon", selection: $icon) {
                        ForEach(["🚗", "🚙", "🏎️", "🛻", "🏍️", "🚐", "🚓", "🚕"], id: \.self) { Text($0).tag($0) }
                    }
                }
                Section("Convoy code") {
                    TextField("e.g. CRUISE7", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled()
                    Button("Join") { c.join(code) }
                    if !c.code.isEmpty { Text("In convoy \(c.code)").foregroundStyle(.secondary) }
                }
                Section("Demo") { Toggle("Simulated drivers", isOn: $c.demo) }
            }
            .navigationTitle("Convoy")
            .onAppear { code = c.code }
        }
    }
}

struct DrivesTab: View {
    @EnvironmentObject var e: Engine
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        stat(String(format: "%.1f", e.drives.reduce(0) { $0 + $1.distance } / 1000), "km")
                        stat("\(e.drives.count)", "drives")
                        stat("\(Int(e.drives.map(\.topSpeed).max() ?? 0))", "top km/h")
                    }
                }
                Section("History") {
                    if e.drives.isEmpty { Text("Drives are recorded automatically using Motion & Fitness.").foregroundStyle(.secondary) }
                    ForEach(e.drives) { d in
                        VStack(alignment: .leading) {
                            Text(d.start.formatted(.dateTime.weekday().day().month().hour().minute())).bold()
                            let mins = Int((d.end ?? d.start).timeIntervalSince(d.start) / 60)
                            Text("\(km(d.distance)) · \(mins) min · top \(Int(d.topSpeed)) km/h").font(.caption).foregroundStyle(.secondary)
                        }
                    }.onDelete(perform: e.deleteDrives)
                }
            }.navigationTitle("Drives")
        }
    }
    private func stat(_ v: String, _ l: String) -> some View {
        VStack { Text(v).font(.title2.bold()); Text(l).font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity)
    }
}

struct ZonesTab: View {
    @EnvironmentObject var e: Engine
    @State private var name = ""
    @State private var radius = 300.0
    var body: some View {
        NavigationStack {
            Form {
                Section(footer: Text("Inside a zone your position is hidden from your convoy. Zones stay on this phone.")) {
                    TextField("Zone name, e.g. Home", text: $name)
                    Picker("Radius", selection: $radius) { Text("150 m").tag(150.0); Text("300 m").tag(300.0); Text("600 m").tag(600.0) }
                    Button("Add zone at my location") { e.addZone(name, radius: radius); name = "" }.disabled(e.location == nil)
                }
                Section("Your zones") {
                    ForEach(e.zones) { z in Text("\(z.name) · \(Int(z.radius)) m") }.onDelete(perform: e.deleteZones)
                }
            }.navigationTitle("Safe Zones")
        }
    }
}
