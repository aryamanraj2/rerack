import SwiftUI

struct TubScreen: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("No tub checked yet", systemImage: "waterbottle")
                .navigationTitle("Tub")
        }
    }
}
