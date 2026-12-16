import SwiftUI

@main
public struct GenesisApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = AppStore()
    @State private var didRegisterBackgroundTask = false

    public init() {}

    public var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(store)
                .onAppear {
                    guard !didRegisterBackgroundTask else { return }
                    didRegisterBackgroundTask = true
                    BackgroundRefreshManager.shared.register {
                        await store.performBackgroundLibraryRefresh()
                    }
                }
                .onOpenURL { url in
                    if url.scheme?.lowercased() != "genesis" {
                        store.handleIncomingFileURL(url)
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background && store.backgroundRefreshEnabled {
                        BackgroundRefreshManager.shared.scheduleNextRefresh()
                    }
                }
        }
    }
}
