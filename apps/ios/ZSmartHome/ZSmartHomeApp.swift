import SwiftUI

@main
struct ZSmartHomeApp: App {
    @StateObject private var viewModel = GarageViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .preferredColorScheme(.dark)
        }
    }
}
