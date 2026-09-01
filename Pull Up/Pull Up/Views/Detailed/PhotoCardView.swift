//
//  PhotoCardView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/10/26.
//

import SwiftUI
import Kingfisher

/// The main view for pulled up 2-sided posts
struct PhotoCardView: View {
    
    // MARK: - Properties
    
    @ObservedObject private var networkManager = NetworkManager.shared
    @State private var showingFront = false
    let photo: PullUpPhoto
    let timeAgo: String
    var onLongPress: (() -> Void)? = nil

    // MARK: - UI
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomTrailing) {
                photoImage
                if !photo.reactions.isEmpty {
                    ReactionsRowView(
                        reactions: photo.reactions,
                        currentUserId: networkManager.currentUser?.id,
                        isPostAuthor: photo.author.id == networkManager.currentUser?.id
                    )
                    .padding(12)
                }
            }
            authorInfo
        }
    }

    // MARK: - Supporting

    private var photoImage: some View {
        ZStack(alignment: .topTrailing) {
            KFImage(URL(string: showingFront ? photo.frontImageUrl : photo.backImageUrl))
                .placeholder {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Constants.Colors.white.opacity(0.1))
                        .frame(maxWidth: .infinity)
                        .frame(height: 400)
                }
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 400)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .onLongPressGesture { onLongPress?() }
            VStack {
                HStack {
                    if photo.author.id == networkManager.currentUser?.id {
                        shareButton
                    }
                    Spacer()
                    rotateButton
                }
                Spacer()
            }
            .padding(12)
        }
    }

    private var authorInfo: some View {
        HStack {
            ProfileImageView(user: photo.author, size: 32, tappable: true)
            VStack(alignment: .leading, spacing: 2) {
                Text(photo.author.name)
                    .font(Constants.Fonts.bodyBold)
                    .foregroundStyle(Constants.Colors.white)
                    .lineLimit(1)
                Text(timeAgo)
                    .font(Constants.Fonts.labelLight)
                    .foregroundStyle(Constants.Colors.grayPale)
            }
            Spacer()
            Text(photo.post?.title ?? "deleted plan")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.7))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Constants.Colors.white.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .truncationMode(.tail)
        }
        .padding(.top, 12)
    }
    
    private var rotateButton: some View {
        Button {
            showingFront.toggle()
        } label: {
            Image(systemName: showingFront ? "camera.rotate" : "camera.rotate.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Constants.Colors.white)
                .padding(10)
                .background(Color.black.opacity(0.4))
                .clipShape(Circle())
                .contentShape(Circle())
        }
    }

    private var shareButton: some View {
        Button {
            Task {
                if let shareImage = await renderShareImage(photo: photo, timeAgo: timeAgo) {
                    let av = UIActivityViewController(activityItems: [shareImage], applicationActivities: nil)
                    if let windowScene = UIApplication.shared.connectedScenes
                        .compactMap({ $0 as? UIWindowScene })
                        .first(where: { $0.activationState == .foregroundActive }),
                       let rootVC = windowScene.windows.first(where: { $0.isKeyWindow })?.rootViewController {
                        var topVC = rootVC
                        while let presented = topVC.presentedViewController {
                            topVC = presented
                        }
                        topVC.present(av, animated: true)
                    }
                }
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Constants.Colors.white)
                .padding(10)
                .background(Color.black.opacity(0.4))
                .clipShape(Circle())
                .contentShape(Circle())
        }
    }
}
