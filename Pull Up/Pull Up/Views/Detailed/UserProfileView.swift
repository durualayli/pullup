//
//  UserProfileView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/11/26.
//

import SwiftUI
import Kingfisher

/// The main view for a user's profile
struct UserProfileView: View {
    
    // MARK: - Properties
    
    @StateObject private var viewModel: UserProfileViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhotoId: SelectedPhotoId? = nil
    @State private var fullScreenImageUrl: String? = nil
    private let columns = [
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2)
    ]
    
    init(user: User) {
        _viewModel = StateObject(wrappedValue: UserProfileViewModel(user: user))
    }

    // MARK: - UI

    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    profileHeader
                    photosGrid
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Constants.Colors.titleColor)
                }
            }
        }
        .fullScreenCover(item: $selectedPhotoId) { selected in
            UserPhotosScrollView(
                photos: viewModel.photos,
                startingPhotoId: selected.id
            )
        }
        .fullScreenCover(item: Binding(
            get: { fullScreenImageUrl.map { IdentifiableString(value: $0) } },
            set: { fullScreenImageUrl = $0?.value }
        )) { wrapped in
            FullScreenImageView(imageUrl: wrapped.value)
                .presentationBackground(.black)
        }
        .task {
            await viewModel.fetchPhotos()
        }
    }

    // MARK: - Supporting

    private var profileHeader: some View {
        VStack(spacing: 12) {
            Button {
                if let url = viewModel.user.profileImageUrl {
                    fullScreenImageUrl = url
                }
            } label: {
                ProfileImageView(user: viewModel.user, size: 80, tappable: false)
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
            }
            Text(viewModel.user.name)
                .font(Constants.Fonts.s2)
                .foregroundStyle(Constants.Colors.white)
                .lineLimit(1)
            if viewModel.user.id == NetworkManager.shared.currentUser?.id {
                shareButton
            }
            Text("@\(viewModel.user.username ?? "")")
                .font(Constants.Fonts.labelBold)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .lineLimit(1)
            statsRow
        }
        .padding(.top, 20)
    }

    private var shareButton: some View {
        Button {
            let appStoreLink = "https://apps.apple.com/app/id6786089615"
            let message = "join me on Pull Up! 👋 \(appStoreLink)"
            let av = UIActivityViewController(activityItems: [message], applicationActivities: nil)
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
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 16))
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
        }
    }

    private var statsRow: some View {
        HStack(spacing: 32) {
            if viewModel.isFriend {
                VStack(spacing: 4) {
                    Text("\(viewModel.photos.count)")
                        .font(Constants.Fonts.h3)
                        .foregroundStyle(Constants.Colors.white)
                    Text("pulled ups")
                        .font(Constants.Fonts.labelLight)
                        .foregroundStyle(Constants.Colors.white.opacity(0.6))
                        .lineLimit(1)
                }
                if viewModel.personalStreak > 0 {
                    VStack(spacing: 4) {
                        HStack(spacing: 4) {
                            Text("🔥").font(.system(size: 16))
                            Text("\(viewModel.personalStreak)")
                                .font(Constants.Fonts.h3)
                                .foregroundStyle(Constants.Colors.white)
                        }
                        Text("day streak")
                            .font(Constants.Fonts.labelLight)
                            .foregroundStyle(Constants.Colors.white.opacity(0.6))
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    private var photosGrid: some View {
        Group {
            if viewModel.isLoading {
                ProgressView().tint(Constants.Colors.white).padding(.top, 40)
            } else if !viewModel.isFriend {
                notFriendsYetView
            } else if viewModel.photos.isEmpty {
                emptyState
            } else {
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(viewModel.photos) { photo in
                        Button {
                            selectedPhotoId = SelectedPhotoId(id: photo.id)
                        } label: {
                            KFImage(URL(string: photo.backImageUrl))
                                .placeholder {
                                    Rectangle().fill(Constants.Colors.white.opacity(0.1))
                                }
                                .resizable()
                                .scaledToFill()
                                .frame(
                                    width: (UIScreen.main.bounds.width - 4) / 3,
                                    height: (UIScreen.main.bounds.width - 4) / 3
                                )
                                .clipped()
                        }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Text("no pulled ups yet")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
            if viewModel.user.id == NetworkManager.shared.currentUser?.id {
                Text("pull up to a plan to see your photos here")
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white.opacity(0.4))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, 40)
    }
    
    private var notFriendsYetView: some View {
        VStack(spacing: 12) {
            Text("not friends yet")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
            Text("add \(viewModel.user.name) to see their pulled ups and streak")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 40)
    }
}
