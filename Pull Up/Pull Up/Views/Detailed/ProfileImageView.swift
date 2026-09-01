//
//  ProfileImageView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/11/26.
//

import SwiftUI
import Kingfisher

/// The main view for the profile image circles
struct ProfileImageView: View {
    
    // MARK: - Properties
    
    let user: User?
    let size: CGFloat
    var tappable: Bool = false
    @State private var showProfile = false

    // MARK: - UI
    
    var body: some View {
        let imageView = Group {
            if let urlString = user?.profileImageUrl,
               let url = URL(string: urlString) {
                KFImage(url)
                    .placeholder {
                        Circle().fill(Constants.Colors.white.opacity(0.3))
                    }
                    .resizable()
                    .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .foregroundStyle(Constants.Colors.white)
                    .symbolRenderingMode(.hierarchical)
            }
        }
        if tappable, let user {
            Button {
                showProfile = true
            } label: {
                imageView
            }
            .fullScreenCover(isPresented: $showProfile) {
                NavigationStack {
                    UserProfileView(user: user)
                }
            }
        } else {
            imageView
        }
    }
}
