//
//  PlansView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/2/26.
//

import SwiftUI
import ConfettiSwiftUI
import Kingfisher

/// The main view for the plans page
struct PlansView: View {
    
    // MARK: - Properties
    
    @EnvironmentObject private var badgeManager: BadgeManager
    @EnvironmentObject private var loginViewModel: LoginViewModel
    @ObservedObject private var networkManager = NetworkManager.shared
    @ObservedObject var viewModel: PlansViewModel
    @State private var screen = 0
    @State private var confettiCounter = 0
    @State private var selectedPost: Int? = nil
    @State private var postToDelete: Post? = nil
    @State private var showDeleteAlert = false
    @State private var selectedPlanPost: Post? = nil
    @State private var showDeletedBanner = false
    @State private var showSettings = false
    @State private var fullScreenImageUrl: String? = nil
    
    init(viewModel: PlansViewModel) {
        self.viewModel = viewModel
    }
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral
                .ignoresSafeArea()
            VStack (alignment: .leading, spacing: 20) {
                header
                if showDeletedBanner { deletedBanner }
                picker
                plansFeed
            }
            .padding(.top, 12)
            .padding(.horizontal, 18)
            .confettiCannon(
                trigger: $confettiCounter,
                num: 100,
                confettis: [.shape(.slimRectangle),.shape(.square)],
                colors: [Constants.Colors.white],
                rainHeight: 600,
                openingAngle: Angle(degrees: 20),
                closingAngle: Angle(degrees: 160),
                radius: 300
            )
            .sheet(item: $selectedPost) { postId in
                if let post = viewModel.going.first(where: { $0.id == postId }) ?? viewModel.past.first(where: { $0.id == postId }) {
                    AttendeesView(post: post)
                        .presentationCornerRadius(20)
                        .presentationDetents([.medium])
                }
            }
            .fullScreenCover(item: $selectedPlanPost) { post in
                PullUpCameraView(
                    post: post,
                    retakesLeft: viewModel.retakesLeft(for: post.id),
                    onRetake: { viewModel.useRetake(for: post.id) }
                ) { photo in
                    viewModel.markPostDone(postId: post.id)
                    confettiCounter += 1
                }
            }
            .fullScreenCover(item: Binding(
                get: { fullScreenImageUrl.map { IdentifiableString(value: $0) } },
                set: { fullScreenImageUrl = $0?.value }
            )) { wrapped in
                FullScreenImageView(imageUrl: wrapped.value)
                    .presentationBackground(.black)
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
            .onAppear {
                if badgeManager.planWasCancelled { showBanner() }
            }
            .onChange(of: badgeManager.planWasCancelled) { _, isCancelled in
                if isCancelled { showBanner() }
            }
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
                Text("my plans")
                    .font(Constants.Fonts.s1)
                    .foregroundStyle(Constants.Colors.titleColor)
                Text("things you posted or joined")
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
    
    private var picker: some View {
        Picker("", selection: $screen) {
            Text("going").tag(0)
            Text("past").tag(1)

        }
        .pickerStyle(.segmented)
    }
    
    private var deletedBanner: some View {
        HStack {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(Constants.Colors.white)
            Text("a plan you joined was cancelled")
                .font(Constants.Fonts.labelMedium)
                .foregroundStyle(Constants.Colors.white)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Constants.Colors.white.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .transition(.move(edge: .top).combined(with: .opacity))
    }
    
    private var emptyGoingView: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("no plans at the moment ✨")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .multilineTextAlignment(.center)
            Text("join a friend's plan or post your own")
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
    
    private var emptyPastView: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("no past plans yet 📸")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .multilineTextAlignment(.center)
            Text("show up to your first plan to prove it")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
    }
    
    private var plansFeed: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                if (screen == 0 ? viewModel.going : viewModel.past).isEmpty {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(Constants.Colors.white)
                            .padding(.top, 40)
                            .frame(maxWidth: .infinity)
                    } else {
                        if screen == 0 {
                            emptyGoingView
                        } else {
                            emptyPastView
                        }
                    }
                } else {
                    ForEach(screen == 0 ? viewModel.going : viewModel.past) { post in
                        planCard(post: post)
                    }
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.going)
                }
            }
        }
        .refreshable {
            await viewModel.fetchPlans()
        }
    }

    private func showBanner() {
        withAnimation(.spring()) { showDeletedBanner = true }
        Task {
            try? await Task.sleep(for: .seconds(3))
            withAnimation(.spring()) {
                showDeletedBanner = false
                badgeManager.planWasCancelled = false
                badgeManager.hasNewInPlans = false
                viewModel.deletedPostIds.removeAll()
            }
        }
    }
    
    private func planCard(post: Post) -> some View {
        let isInPast = viewModel.past.contains(where: { $0.id == post.id
        })
        return VStack(spacing: 12) {
            Group {
                if let urlString = post.imageUrl,
                   let url = URL(string: urlString) {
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
            .frame(maxWidth: .infinity, minHeight: 140, idealHeight: 140, maxHeight: 140)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture {
                if let urlString = post.imageUrl {
                    fullScreenImageUrl = urlString
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ProfileImageView(user: post.author, size: 36, tappable: true)
                    VStack(alignment: .leading) {
                        Text(post.author.name)
                            .font(Constants.Fonts.bodySemibold)
                            .foregroundStyle(Constants.Colors.white)
                            .lineLimit(1)
                        Text(viewModel.timeAgo(from: post.createdAt))
                            .font(Constants.Fonts.bodyLight)
                            .foregroundStyle(Constants.Colors.grayPale)
                            .lineLimit(1)
                    }
                    Spacer()
                    let isDone = viewModel.isUserDone(post: post) || viewModel.optimisticDoneIds.contains(post.id)
                    if isDone {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Constants.Colors.white)
                            .font(.system(size: 24))
                    } else {
                        Button {
                            selectedPlanPost = post
                        } label: {
                            Text("show up 📸")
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
                VStack(alignment: .leading) {
                    Text(post.title)
                        .font(Constants.Fonts.bodyBold)
                        .foregroundStyle(Constants.Colors.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .truncationMode(.tail)
                    Text(post.time)
                        .font(Constants.Fonts.bodyMedium)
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
                                    .font(Constants.Fonts.labelNormal)
                                    .foregroundStyle(Constants.Colors.grayPale)
                                    .fixedSize()
                                    .lineLimit(1)
                                if !isInPast && badgeManager.newAttendeePostIds.contains(post.id) {
                                    Circle()
                                        .fill(Color.red)
                                        .frame(width: 6, height: 6)
                                        .offset(x: 5, y: -3)
                                }
                            }
                        }
                    }
                    Spacer()
                    if !isInPast {
                        if post.author.id ==
                            networkManager.currentUser?.id {
                            if post.isLocked {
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
                            }
                        } else if post.attendees.contains(where: { $0.user.id == networkManager.currentUser?.id }) {
                            Button {
                                Task { await viewModel.leavePlan(postId: post.id) }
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
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .glass()
        .opacity(viewModel.isUserDone(post: post) ? 0.7 : 1)
        .contextMenu {
            if post.author.id == networkManager.currentUser?.id && !isInPast && !post.attendees.contains(where: { $0.isDone }) {
                Button(role: .destructive) {
                    postToDelete = post
                    showDeleteAlert = true
                } label: {
                    Label("delete post", systemImage: "trash")
                }
            }
        }
        .customShadow()
    }
}

// MARK: - Previews

#Preview {
    PlansView(viewModel: PlansViewModel())
        .environmentObject(BadgeManager())
        .environmentObject(LoginViewModel())
}
