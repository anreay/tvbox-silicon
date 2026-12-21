import SwiftUI
import TVCore

/// The small "New" tag some rows still carry.
struct NewBadge: View {
    var body: some View {
        Text(L10n.text("New"))
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Brand.onAccent)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Brand.accent, in: Capsule())
    }
}
