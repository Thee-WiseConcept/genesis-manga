import SwiftUI

@main
public struct GenesisApp: App {
    @State private var store = AppStore()

    public init() {}

    public var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(store)
                .onOpenURL { url in
                    store.handleIncomingFileURL(url)
                }
        }
    }
}
