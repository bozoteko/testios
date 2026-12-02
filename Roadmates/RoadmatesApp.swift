import SwiftUI

@main
struct RoadmatesApp: App {
    @StateObject private var engine = Engine()
    @StateObject private var convoy = ConvoyService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
                .environmentObject(convoy)
                .onAppear { engine.start() }
        }
    }
}
