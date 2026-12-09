import AppKit
import SwiftUI

extension ProfileColor {
    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .teal: .teal
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .graphite: Color(nsColor: .systemGray)
        }
    }

    var name: String { rawValue.capitalized }
}

struct ProfileAvatar: View {
    let emoji: String
    let color: ProfileColor
    let size: CGFloat
    var shadow = true

    var body: some View {
        Circle()
            .fill(color.color.gradient)
            .overlay {
                Text(emoji)
                    .font(.system(size: size * 0.46))
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(shadow ? 0.16 : 0), radius: size * 0.07, y: size * 0.04)
            .accessibilityHidden(true)
    }
}

/// Green dot on an avatar's edge, ringed with the window background so it reads on any avatar color.
struct RunningBadge: View {
    var size: CGFloat = 18

    var body: some View {
        Circle()
            .fill(.green)
            .frame(width: size, height: size)
            .background(Circle().fill(Color(nsColor: .windowBackgroundColor)).padding(-3))
            .accessibilityHidden(true)
    }
}
