import SwiftUI

struct HomeScreen: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("No session planned yet", systemImage: "house")
                .navigationTitle("Home")
        }
    }
}
