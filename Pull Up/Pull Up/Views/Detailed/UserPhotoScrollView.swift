//
//  UserPhotoScrollView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/27/26.
//

import SwiftUI

/// The main view for the scrollable view of a user's pull up photos
struct UserPhotosScrollView: View {
    
    // MARK: - Properties
    
    let startingPhotoId: Int
    @StateObject private var viewModel: UserPhotoScrollViewModel
    @ObservedObject private var networkManager = NetworkManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var reactingToPhotoId: Int? = nil
    @State private var reportTarget: ReportTarget? = nil
    
    init(photos: [PullUpPhoto], startingPhotoId: Int) {
        self.startingPhotoId = startingPhotoId
        _viewModel = StateObject(wrappedValue: UserPhotoScrollViewModel(photos: photos))
    }
    
    // MARK: - UI
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            Constants.Colors.coral.ignoresSafeArea()
            photoFeed
            backButton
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
    }
    
    // MARK: - Supporting
    
    private var photoFeed: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 32) {
                    ForEach(viewModel.photos) { photo in
                        photoCard(photo: photo)
                            .id(photo.id)
                            .padding(.horizontal, 18)
                    }
                }
                .padding(.top, 60)
                .padding(.bottom, 20)
            }
            .onAppear {
                proxy.scrollTo(startingPhotoId, anchor: .top)
            }
        }
    }
    
    private func photoCard(photo: PullUpPhoto) -> some View {
        PhotoCardView(
            photo: photo,
            timeAgo: timeAgo(from: photo.createdAt)
        ) {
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
    
    private var backButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Constants.Colors.titleColor)
                .padding(16)
        }
    }
    
    private func timeAgo(from dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: dateString) else { return "" }
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(seconds / 60)m ago" }
        if seconds < 86400 { return "\(seconds / 3600)h ago" }
        return "\(seconds / 86400)d ago"
    }
}
