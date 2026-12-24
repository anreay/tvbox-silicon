//
//  NewBadge.swift
//  TVBox
//
//  The "New" pill beside a row with something in it the viewer has not seen. Festival rows show a gift instead.
//

import SwiftUI
import TVCore

struct NewBadge: View {
    var symbol: String?
    var body: some View {
        Group {
            if let symbol { Image(systemName: symbol).accessibilityLabel(L10n.text("New")) } else { Text(L10n.text("New")) }
        }
        .font(.caption2.weight(.bold)).foregroundStyle(Brand.onAccent)
        .padding(.horizontal, 7).padding(.vertical, 2)
        .background(Brand.accent, in: Capsule())
    }
}
