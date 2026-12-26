import SwiftUI

@main
struct SiloDemoApp: App {
    private let dependencies = AppDependencies.bootstrap()

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let renderer = UserDefaults.standard.string(forKey: "siloProfile"),
               ["metal", "canvas"].contains(renderer) {
                RecordProfile(record: dependencies.record, metal: renderer == "metal")
                    .preferredColorScheme(.dark)
            } else {
                DemoRoot(dependencies: dependencies).preferredColorScheme(.dark)
            }
            #else
            DemoRoot(dependencies: dependencies).preferredColorScheme(.dark)
            #endif
        }
    }
}
