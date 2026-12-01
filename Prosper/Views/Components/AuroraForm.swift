import SwiftUI

/// A system `Form` on the app's own colours (UX-35). Left alone, a form sits
/// on the system's grey and black, which in dark mode is a different app from
/// the navy of Today, Insights and Lock. The rows and controls stay Apple's.
struct AuroraForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form {
            // On a Group, so it lands on every section and through it on
            // every row.
            Group { content }
                .listRowBackground(ProsperColor.surface)
        }
        .scrollContentBackground(.hidden)
        .background(ProsperColor.ground)
    }
}
