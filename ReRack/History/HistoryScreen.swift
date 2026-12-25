import SwiftUI

struct HistoryScreen: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("No finished workouts yet", systemImage: "clock.arrow.circlepath")
                .navigationTitle("History")
        }
    }
}
