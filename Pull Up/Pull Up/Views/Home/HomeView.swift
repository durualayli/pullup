//
//  HomeView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/2/26.
//

import SwiftUI
import Kingfisher

/// The main view for the home feed page
struct HomeView: View {
    
    // MARK: - Properties
    
    @EnvironmentObject private var badgeManager: BadgeManager
    @EnvironmentObject private var loginViewModel: LoginViewModel
    @ObservedObject var viewModel: HomeViewModel
    @ObservedObject private var networkManager = NetworkManager.shared
    @StateObject private var locationManager = LocationManager()
    @State private var showCreatePost = false
    @State private var showSettings = false
    @State private var selectedPost: Int? = nil
    @State private var postToDelete: Post? = nil
    @State private var showDeleteAlert = false
    @State private var reactingToPostId: Int? = nil
    @State private var reportTarget: ReportTarget? = nil
    @State private var fullScreenImageUrl: String? = nil
    
    // MARK: - UI
    
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                header
                newPost.customShadow()
                feedContent
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .refreshable {
                badgeManager.markAllPostsSeen()
                await viewModel.fetchPosts(showLoading: false)
            }
            .alert("delete post?", isPresented: $showDeleteAlert) {
                Button("delete", role: .destructive) {
                    let postId = postToDelete?.id
                    Task { if let id = postId { await viewModel.deletePost(postId: id) } }
                }
                Button("cancel", role: .cancel) {}
            } message: {
                Text("this can't be undone")
            }
            .sheet(item: $reactingToPostId) { postId in
                let post = viewModel.posts.first(where: { $0.id == postId })
                let currentReaction = post?.reactions.first(where: {
                    $0.user?.id == networkManager.currentUser?.id
                })?.emoji
                ReactionPickerView(
                    onSelect: { emoji in
                        Task {
                            if currentReaction == emoji {
                                await viewModel.removeReaction(postId: postId)
                            } else {
                                await viewModel.addReaction(postId: postId, emoji: emoji)
                            }
                        }
                        reactingToPostId = nil
                    },
                    currentUserReaction: currentReaction, onDismiss: { reactingToPostId = nil }
                )
                .presentationDetents([.height(250)])
                .presentationCornerRadius(20)
            }
            .sheet(item: $selectedPost) { postId in
                if let post = viewModel.posts.first(where: { $0.id == postId }) {
                    AttendeesView(post: post)
                        .presentationCornerRadius(20)
                        .presentationDetents([.medium])
                }
            }
            .sheet(item: $reportTarget) { target in
                ReportView(targetType: target.type, targetId: target.id)
                    .presentationBackground(Constants.Colors.coral)
            }
            .sheet(isPresented: $showCreatePost) {
                CreatePostView {
                    await viewModel.fetchPosts()
                }
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(20)
                .presentationDragIndicator(.visible)
            }
            .fullScreenCover(item: Binding(
                get: { fullScreenImageUrl.map { IdentifiableString(value: $0) } },
                set: { fullScreenImageUrl = $0?.value }
            )) { wrapped in
                FullScreenImageView(imageUrl: wrapped.value)
                    .presentationBackground(.black)
            }
        }
        .navigationDestination(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(loginViewModel)
        }
    }

    // MARK: - Supporting
    
    private var feedContent: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Constants.Colors.white)
                        .padding(.top, 40)
                        .frame(maxWidth: .infinity)
                } else if viewModel.posts.isEmpty {
                    emptyFeedView
                } else {
                    ForEach(viewModel.posts) { post in
                        postCard(post: post).customShadow()
                    }
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.posts)
                }
            }
        }
    }

    private var emptyFeedView: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("no posts yet 👀")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .multilineTextAlignment(.center)
            Text("invite your friends to start pulling up")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
            Button {
                let appStoreLink = "https://apps.apple.com/app/id6786089615"
                let message = "join me on Pull Up! 👋 \(appStoreLink)"
                let av = UIActivityViewController(activityItems: [message], applicationActivities: nil)
                if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let window = windowScene.windows.first,
                   let rootVC = window.rootViewController {
                    rootVC.present(av, animated: true)
                }
            } label: {
                HStack {
                    Image(systemName: "person.badge.plus")
                    Text("invite friends")
                        .font(Constants.Fonts.labelBold)
                }
                .foregroundStyle(Constants.Colors.coral)
                .padding(6)
                .background(Constants.Colors.titleColor.opacity(0.9))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .frame(maxWidth: .infinity)
                .contentShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.top, 120)
    }
    
    private var header: some View {
        HStack {
            VStack (alignment: .leading, spacing: 0){
                Text ("pull up?")
                    .font(Constants.Fonts.s1)
                    .foregroundStyle(Constants.Colors.titleColor)
                Text("\(subtitle)\(locationManager.city.isEmpty ? "" : " | \(locationManager.city)")")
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
    
    private var newPost: some View {
        Button {
            showCreatePost = true
        } label: {
            HStack (spacing: 16) {
                ProfileImageView(user: networkManager.currentUser, size: 32, tappable: true)
                Text ("what are you doing today?")
                    .font(Constants.Fonts.f3)
                    .foregroundStyle(Constants.Colors.white)
                    .fixedSize()
                Spacer()
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 32))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Constants.Colors.white)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(Constants.Colors.white.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .contentShape(RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(LinearGradient(
                        colors: [
                            Constants.Colors.white.opacity(0.1),
                            Constants.Colors.white.opacity(0.5)
                        ], startPoint: .top, endPoint: .bottom
                    ), lineWidth: 1)
            )
        }
    }
    
    private var subtitle: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let timeOfDay: String
        switch hour {
        case 5..<12: timeOfDay = "morning"
        case 12..<17: timeOfDay = "afternoon"
        case 17..<21: timeOfDay = "evening"
        default: timeOfDay = "night"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        let day = formatter.string(from: Date()).lowercased()
        return "\(day) \(timeOfDay)"
    }
    
    private func postCard(post: Post) -> some View {
        let currentUserId = networkManager.currentUser?.id
        let attendees = post.attendees
        let currentUserAttendance = attendees.first(where: { $0.user.id == currentUserId })
        let isPast = currentUserAttendance?.isDone == true
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Group {
                    if let imageUrl = post.imageUrl, let url = URL(string: imageUrl) {
                        KFImage(url)
                            .placeholder {
                                Rectangle().fill(Constants.Colors.white.opacity(0.1))
                            }
                            .resizable()
                            .scaledToFill()
                    } else {
                        Rectangle().fill(Constants.Colors.white.opacity(0.1))
                    }
                }
                .frame(width: 150, height: 140)
                .clipped()
                .clipShape(UnevenRoundedRectangle(
                    topLeadingRadius: 20,
                    bottomLeadingRadius: 20,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 0))
                .onTapGesture {
                    if let imageUrl = post.imageUrl {
                        fullScreenImageUrl = imageUrl
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        ProfileImageView(user: post.author, size: 32, tappable: true)
                        VStack(alignment: .leading) {
                            Text(post.author.name)
                                .font(Constants.Fonts.labelSemibold)
                                .foregroundStyle(Constants.Colors.white)
                                .lineLimit(1)
                            Text(viewModel.timeAgo(from: post.createdAt))
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                        Spacer()
                        if badgeManager.isNewPost(post) {
                            Text("new")
                                .font(Constants.Fonts.labelBold)
                                .foregroundStyle(Constants.Colors.coral)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(Constants.Colors.white.opacity(0.8))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        Button {
                            sharePost(post)
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 16))
                                .foregroundStyle(Constants.Colors.white.opacity(0.8))
                        }
                    }
                    VStack(alignment: .leading) {
                        Text(post.title)
                            .font(Constants.Fonts.labelBold)
                            .foregroundStyle(Constants.Colors.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .truncationMode(.tail)
                        Text(post.time)
                            .font(Constants.Fonts.labelMedium)
                            .foregroundStyle(Constants.Colors.grayPale)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .truncationMode(.tail)
                    }
                    HStack (spacing: 4) {
                        Button {
                            selectedPost = post.id
                        } label: {
                            HStack(spacing: 8) {
                                StackedProfilesView(users: post.attendees.map { $0.user })
                                ZStack(alignment: .topTrailing) {
                                    Text("\(post.going) going")
                                        .font(Constants.Fonts.labelLight)
                                        .foregroundStyle(Constants.Colors.grayPale)
                                        .fixedSize()
                                        .lineLimit(1)
                                    if badgeManager.newAttendeePostIds.contains(post.id) {
                                        Circle()
                                            .fill(Color.red)
                                            .frame(width: 6, height: 6)
                                            .offset(x: 5, y: -3)
                                    }
                                }
                            }
                        }
                        Spacer()
                        Group {
                            if isPast {
                                Text("past ✓")
                                    .font(Constants.Fonts.labelBold)
                                    .foregroundStyle(Constants.Colors.white.opacity(0.4))
                            } else if post.isLocked {
                                if post.author.id == networkManager.currentUser?.id {
                                    Button {
                                        Task { await viewModel.unlockPost(postId: post.id) }
                                    } label: {
                                        Text("unlock 🔓")
                                            .font(Constants.Fonts.labelBold)
                                            .foregroundStyle(Constants.Colors.white.opacity(0.6))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 3)
                                            .background(Constants.Colors.titleColor.opacity(0.1))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                            .contentShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                } else {
                                    Text("locked")
                                        .font(Constants.Fonts.labelBold)
                                        .foregroundStyle(Constants.Colors.white.opacity(0.4))
                                }
                            } else if post.author.id == networkManager.currentUser?.id {
                                Button {
                                    Task { await viewModel.lockPost(postId: post.id) }
                                } label: {
                                    Text("lock it in")
                                        .font(Constants.Fonts.labelBold)
                                        .foregroundStyle(Constants.Colors.coral)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Constants.Colors.titleColor)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .contentShape(RoundedRectangle(cornerRadius: 8))
                                }
                            } else if post.attendees.contains(where: { $0.user.id == networkManager.currentUser?.id }) {
                                Button {
                                    Task { await viewModel.leavePost(postId: post.id) }
                                } label: {
                                    Text("i'm out")
                                        .font(Constants.Fonts.labelBold)
                                        .foregroundStyle(Constants.Colors.coral)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Constants.Colors.titleColor)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .contentShape(RoundedRectangle(cornerRadius: 8))
                                }
                            } else {
                                Button {
                                    Task { await viewModel.joinPost(postId: post.id) }
                                } label: {
                                    Text("i'm in")
                                        .font(Constants.Fonts.labelBold)
                                        .foregroundStyle(Constants.Colors.coral)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Constants.Colors.titleColor)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .contentShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                        .fixedSize()
                    }
                }
            }
            .padding(.trailing, 14)
            .background(Constants.Colors.white.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(
                        LinearGradient(
                            colors: [Constants.Colors.white.opacity(0.1), Constants.Colors.white.opacity(0.5)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
            .contextMenu {
                ForEach(["🔥", "❤️", "👀", "🙌"], id: \.self) { emoji in
                    Button {
                        Task {
                            if post.reactions.first(where: { $0.user?.id == currentUserId })?.emoji == emoji {
                                await viewModel.removeReaction(postId: post.id)
                            } else {
                                await viewModel.addReaction(postId: post.id, emoji: emoji)
                            }
                        }
                    } label: {
                        Text(emoji)
                    }
                }
                Button {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        reactingToPostId = post.id
                    }
                } label: {
                    Label("more reactions", systemImage: "face.smiling")
                }
                Button {
                    reportTarget = ReportTarget(id: post.id, type: "post")
                } label: {
                    Label("report", systemImage: "flag")
                }
                if post.author.id == currentUserId && !isPast && !post.attendees.contains(where: { $0.isDone }) {
                    Divider()
                    Button(role: .destructive) {
                        postToDelete = post
                        showDeleteAlert = true
                    } label: {
                        Label("delete post", systemImage: "trash")
                    }
                }
            }
            if !post.reactions.isEmpty {
                ReactionsRowView(
                    reactions: post.reactions,
                    currentUserId: networkManager.currentUser?.id,
                    isPostAuthor: post.author.id == networkManager.currentUser?.id
                )
                .padding(.leading, 12)
                .padding(.top, -6)
            }
        }
    }
    
    private func sharePost(_ post: Post) {
        let appStoreLink = "https://apps.apple.com/app/id6786089615"
        let message = "\(post.author.name) posted a plan on Pull Up: \"\(post.title)\" — pull up 👉 \(appStoreLink)"
        let av = UIActivityViewController(activityItems: [message], applicationActivities: nil)
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first,
           let rootVC = window.rootViewController {
            rootVC.present(av, animated: true)
        }
    }
}

extension Int: @retroactive Identifiable {
    public var id: Int { self }
}

// MARK: - Previews

#Preview {
    HomeView(viewModel: HomeViewModel())
        .environmentObject(BadgeManager())
        .environmentObject(LoginViewModel())
}
