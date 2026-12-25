import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Home", systemImage: "house") { HomeScreen() }
            Tab("Gym", systemImage: "dumbbell") { GymScreen() }
            Tab("Tub", systemImage: "waterbottle") { TubScreen() }
            Tab("History", systemImage: "clock.arrow.circlepath") { HistoryScreen() }
        }
    }
}
