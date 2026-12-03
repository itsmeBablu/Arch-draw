import SwiftUI

@main struct SmartBAUArchApp: App {
    @StateObject private var store = ProjectStore()
    var body: some Scene { WindowGroup { EditorView(store: store) } }
}
