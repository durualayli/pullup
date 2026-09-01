//
//  MainView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/2/26.
//

import SwiftUI

struct MainView: View {

    // MARK: - Properties

    @EnvironmentObject private var badgeManager: BadgeManager
    @StateObject private var homeViewModel = HomeViewModel()
    @StateObject private var plansViewModel = PlansViewModel()
    @StateObject private var pulledUpViewModel = PulledUpViewModel()
    @StateObject private var friendsViewModel = FriendsViewModel()
    @State private var selectedTab: Screen = .home

    // MARK: - UI

    var body: some View {
        ZStack {
            Constants.Colors.coral
                .ignoresSafeArea()
            TabView(selection: $selectedTab) {
                NavigationStack {
                    HomeView(viewModel: homeViewModel)
                        .environmentObject(badgeManager)
                }
                .tag(Screen.home)
                NavigationStack {
                    PlansView(viewModel: plansViewModel)
                        .environmentObject(badgeManager)
                }
                .tag(Screen.plans)
                NavigationStack {
                    PulledUpView(viewModel: pulledUpViewModel)
                        .environmentObject(badgeManager)
                }
                .tag(Screen.pulledUp)
                NavigationStack {
                    FriendsView(viewModel: friendsViewModel)
                        .environmentObject(badgeManager)
                }
                .tag(Screen.friends)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .safeAreaInset(edge: .bottom) {
                tabBar
            }
            .onChange(of: selectedTab) { old, new in
                switch old {
                case .home: badgeManager.leftFeed()
                case .plans: badgeManager.leftPlans()
                case .friends: badgeManager.leftFriends()
                case .pulledUp: badgeManager.leftPulledUp()
                }
                switch new {
                case .home:
                    badgeManager.markFeedSeen()
                    badgeManager.enteredFeed()
                case .plans:
                    badgeManager.enteredPlans()
                case .pulledUp:
                    badgeManager.enteredPulledUp()
                case .friends:
                    badgeManager.enteredFriends()
                }
            }
        }
        .task {
            badgeManager.observe(homeViewModel: homeViewModel)
            badgeManager.observe(friendsViewModel: friendsViewModel)
            badgeManager.observe(plansViewModel: plansViewModel)
            badgeManager.observe(pulledUpViewModel: pulledUpViewModel)
            if NetworkManager.shared.currentUser == nil {
                NetworkManager.shared.currentUser = try? await NetworkManager.shared.fetchMe()
            }
            if let userId = NetworkManager.shared.currentUser?.id {
                SocketService.shared.connect(userId: userId)
            }
            async let posts: () = homeViewModel.fetchPosts()
            async let friends: () = friendsViewModel.fetchFriends()
            async let plans: () = plansViewModel.fetchPlans()
            async let pulledUp: () = pulledUpViewModel.fetchPhotos()
            await posts
            await friends
            await plans
            await pulledUp
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Task {
                await homeViewModel.fetchPosts(showLoading: false)
                await plansViewModel.fetchPlans()
                await pulledUpViewModel.fetchPhotos()
                await friendsViewModel.fetchPendingOnly()
            }
            if let userId = NetworkManager.shared.currentUser?.id {
                SocketService.shared.connect(userId: userId) {
                    Task {
                        await homeViewModel.fetchPosts(showLoading: false)
                        await plansViewModel.fetchPlans()
                        await pulledUpViewModel.fetchPhotos()
                        await friendsViewModel.fetchPendingOnly()
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToPlans)) { _ in
            selectedTab = .plans
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToFriends)) { _ in
            selectedTab = .friends
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToFeed)) { _ in
            selectedTab = .home
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToPulledUp)) { _ in
            selectedTab = .pulledUp
        }
        .onAppear {
            if let pending = PendingNavigation.pending {
                NotificationCenter.default.post(name: pending, object: nil)
                PendingNavigation.pending = nil
            }
        }
    }

    // MARK: - Supporting

    private var tabBar: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                tabItem(for: .home)
                Spacer()
                tabItem(for: .plans)
                Spacer()
                tabItem(for: .pulledUp)
                Spacer()
                tabItem(for: .friends)
                Spacer()
            }
            .padding(.top, 5)
            .background(Color.clear)
        }
        .padding(.bottom, 5)
    }

    @ViewBuilder
    private func tabItem(for screen: Screen) -> some View {
        switch screen {
        case .home:
            Button {
                if selectedTab == .plans { badgeManager.leftPlans() }
                if selectedTab == .friends { badgeManager.leftFriends() }
                selectedTab = .home
                badgeManager.markFeedSeen()
                badgeManager.enteredFeed()
                badgeManager.hasNewFeedReactions = false
            } label: {
                tabItemView(
                    icon: Image(systemName: "house.fill"),
                    name: "feed",
                    isActive: selectedTab == .home,
                    hasBadge: badgeManager.hasNewPosts || !badgeManager.newAttendeeNonPlanPostIds.isEmpty || badgeManager.hasNewFeedReactions
                )
            }
        case .plans:
            Button {
                if selectedTab == .home { badgeManager.leftFeed() }
                if selectedTab == .friends { badgeManager.leftFriends() }
                selectedTab = .plans
                badgeManager.enteredPlans()
            } label: {
                tabItemView(
                    icon: Image(systemName: "bookmark.fill"),
                    name: "my plans",
                    isActive: selectedTab == .plans,
                    hasBadge: badgeManager.hasNewInPlans
                )
            }
        case .pulledUp:
            Button {
                if selectedTab == .home { badgeManager.leftFeed() }
                if selectedTab == .plans { badgeManager.leftPlans() }
                if selectedTab == .friends { badgeManager.leftFriends() }
                selectedTab = .pulledUp
                badgeManager.hasNewPullUpPhotos = false
                badgeManager.hasNewPulledUpReactions = false
            } label: {
                tabItemView(
                    icon: Image(systemName: "camera.fill"),
                    name: "pulled up",
                    isActive: selectedTab == .pulledUp,
                    hasBadge: badgeManager.hasNewPullUpPhotos || badgeManager.hasNewPulledUpReactions
                )
            }
        case .friends:
            Button {
                if selectedTab == .home { badgeManager.leftFeed() }
                if selectedTab == .plans { badgeManager.leftPlans() }
                selectedTab = .friends
                badgeManager.enteredFriends()
            } label: {
                tabItemView(
                    icon: Image(systemName: "person.2.fill"),
                    name: "friends",
                    isActive: selectedTab == .friends,
                    hasBadge: badgeManager.hasNewFriendRequest || badgeManager.hasAcceptedRequest
                )
            }
        }
    }

    private func tabItemView(icon: Image, name: String, isActive: Bool, hasBadge: Bool = false) -> some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                icon
                    .font(.system(size: 16))
                if hasBadge {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                        .offset(x: 4, y: -4)
                }
            }
            Text(name)
                .font(Constants.Fonts.labelBold)
        }
        .foregroundStyle(isActive ? Constants.Colors.titleColor : Constants.Colors.white.opacity(0.45))
    }
}

// MARK: - Screen Enum

extension MainView {
    enum Screen {
        case home
        case plans
        case pulledUp
        case friends
    }
}

// MARK: - Previews

#Preview {
    MainView()
        .environmentObject(BadgeManager())
        .environmentObject(LoginViewModel())
}
