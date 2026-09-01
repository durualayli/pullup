//
//  StackedProfilesView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/6/26.
//

import SwiftUI

/// The main view for the stacked profile images
struct StackedProfilesView: View {
    
    // MARK: - Properties
    
    let users: [User?]
    let size: CGFloat = 24
    let overlap: CGFloat = 8

    // MARK: - UI
    
    var body: some View {
        let count = min(users.count, 3)
        let totalOverlap = CGFloat(max(count - 1, 0)) * overlap
        HStack(spacing: 0) {
            ForEach(Array(users.prefix(3).enumerated()), id: \.offset) { index, user in
                ProfileImageView(user: user, size: size, tappable: false)
                    .overlay(
                        Circle()
                            .stroke(Constants.Colors.coral, lineWidth: 1)
                    )
                    .offset(x: -CGFloat(index) * overlap)
                    .zIndex(Double(users.count - index))
            }
        }
        .padding(.trailing, -totalOverlap)
    }
}
