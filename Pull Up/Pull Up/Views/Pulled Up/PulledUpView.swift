//
//  PulledUpView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/10/26.
//

import SwiftUI

/// The main view for all the pulled up posts feed
struct PulledUpView: View {
    
    // MARK: - Properties
    
    @EnvironmentObject private var loginViewModel: LoginViewModel
    @ObservedObject private var networkManager = NetworkManager.shared
    @ObservedObject var viewModel: PulledUpViewModel
    @State private var reactingToPhotoId: Int? = nil
    @State private var showSettings = false
    @State private var reportTarget: ReportTarget? = nil

    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                header
                feedContent
            }
            .padding(.top, 12)
            .padding(.horizontal, 18)
        }
        .sheet(item: $reactingToPhotoId) { photoId in
            let photo = viewModel.photos.first(where: { $0.id == photoId })
            let currentReaction = photo?.reactions.first(where: { $0.user?.id == networkManager.currentUser?.id })?.emoji
            ReactionPickerView(
                onSelect: { emoji in
                    Task {
                        if currentReaction == emoji {
                            await viewModel.removeReaction(photoId: photoId)
                        } else {
                            await viewModel.addReaction(photoId: photoId, emoji: emoji)
                        }
                    }
                    reactingToPhotoId = nil
                },
                currentUserReaction: currentReaction,
                onDismiss: { reactingToPhotoId = nil }
            )
            .presentationDetents([.height(250)])
            .presentationCornerRadius(20)
        }
        .sheet(item: $reportTarget) { target in
            ReportView(targetType: target.type, targetId: target.id)
                .presentationBackground(Constants.Colors.coral)
        }
        .navigationDestination(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(loginViewModel)
        }
    }

    // MARK: - Supporting
    
    private var header: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("pulled up")
                    .font(Constants.Fonts.s1)
                    .foregroundStyle(Constants.Colors.titleColor)
                Text("all the pulled ups of your friends")
                    .font(Constants.Fonts.labelMedium)
                    .foregroundStyle(Constants.Colors.grayPale)
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.circle.fill")
                    .font(.system(size: 32))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Constants.Colors.white)
                    .customShadow()
            }
            ProfileImageView(user: networkManager.currentUser, size: 32, tappable: true)
                .customShadow()
        }
    }
    
    private var emptyGoingView: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("no pull ups yet 🌟")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .multilineTextAlignment(.center)
            Text("when your friends pull up, their photos appear here")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
        .padding(.top, 120)
    }
    
    private var feedContent: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
                    .tint(Constants.Colors.white)
                    .padding(.top, 40)
                    .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 32) {
                        if viewModel.photos.isEmpty {
                            emptyGoingView
                        } else {
                            ForEach(viewModel.photos) { photo in
                                photoCard(photo: photo)
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
                .refreshable {
                    await viewModel.fetchPhotos()
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func photoCard(photo: PullUpPhoto) -> some View {
        PhotoCardView(photo: photo, timeAgo: viewModel.timeAgo(from: photo.createdAt)) {
            reactingToPhotoId = photo.id
        }
        .padding(5)
        .contextMenu {
            ForEach(["🔥", "❤️", "👀", "🙌"], id: \.self) { emoji in
                Button {
                    Task {
                        let currentUserId = networkManager.currentUser?.id
                        if photo.reactions.first(where: { $0.user?.id == currentUserId })?.emoji == emoji {
                            await viewModel.removeReaction(photoId: photo.id)
                        } else {
                            await viewModel.addReaction(photoId: photo.id, emoji: emoji)
                        }
                    }
                } label: {
                    Text(emoji)
                }
            }
            Button {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    reactingToPhotoId = photo.id
                }
            } label: {
                Label("more reactions", systemImage: "face.smiling")
            }
            Button {
                reportTarget = ReportTarget(id: photo.id, type: "photo")
            } label: {
                Label("report", systemImage: "flag")
            }
        }
    }
}

// MARK: - Previews

#Preview {
    PulledUpView(viewModel: PulledUpViewModel())
        .environmentObject(LoginViewModel())
}
