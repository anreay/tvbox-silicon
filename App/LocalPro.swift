import SwiftUI
import TVCore

/// Whether this build is in its full (Pro) mode. The server's entitlement and the account that carried it are
/// gone from this build: having a local user on this device — a profile other than the main one — is what makes
/// it Pro. Nothing is gated on this: every Pro feature is unlocked either way, so it only names the state.
@MainActor enum LocalPro {
    static var isOn: Bool { Profiles.shared.all.count > 1 }
}

/// The small vault-gold "Pro" tag beside the user who is signed in.
struct ProChip: View {
    var body: some View {
        Text(L10n.text("Pro"))
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.black)
            .padding(.horizontal, 5).frame(height: 15)
            .background(Capsule().fill(LinearGradient(colors: [Color(red: 1, green: 0.86, blue: 0.5),
                                                              Color(red: 0.9, green: 0.66, blue: 0.24)],
                                                      startPoint: .top, endPoint: .bottom)))
            .accessibilityLabel(L10n.text("Pro"))
    }
}
