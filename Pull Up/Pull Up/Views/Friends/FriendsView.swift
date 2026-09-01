//
//  FriendsView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/2/26.
//

import SwiftUI
import Kingfisher

/// The main view for the friends page
struct FriendsView: View {

    // MARK: - Properties

    @EnvironmentObject private var badgeManager: BadgeManager
    @ObservedObject var viewModel: FriendsViewModel
    @StateObject private var createGroupViewModel = CreateGroupViewModel()
    @State private var showCreateGroup = false
    @State private var groupToEdit: GroupModel? = nil
    @State private var showRemoveAlert = false
    @State private var friendToRemove: Int? = nil

    // MARK: - UI

    var body: some View {
        ZStack {
            Constants.Colors.coral
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                header
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        groups
                        if !viewModel.suggestedUsers.isEmpty {
                            suggestedSection
                        }
                        friends
                    }
                }
                .refreshable {
                    await viewModel.fetchFriends()
                }
            }
            .padding(.top, 12)
            .padding(.horizontal, 18)
        }
        .sheet(item: $groupToEdit) { group in
            EditGroupView(group: group, viewModel: viewModel)
                .presentationCornerRadius(20)
        }
        .sheet(isPresented: $showCreateGroup, onDismiss: {
            createGroupViewModel.selectedIds = []
            createGroupViewModel.errorMessage = nil
        }) {
            CreateGroupView(viewModel: createGroupViewModel) { group in
                viewModel.groups.insert(group, at: 0)
            }
            .presentationCornerRadius(20)
        }
        .navigationDestination(for: String.self) { value in
            if value == "addFriends" {
                AddFriendsView(
                    initialSuggestedUsers: viewModel.suggestedUsers,
                    onFriendAdded: { newFriend in
                        viewModel.friends.insert(newFriend, at: 0)
                        viewModel.newFriendIds.insert(newFriend.id)
                        viewModel.acceptedByMeIds.insert(newFriend.id)
                    },
                    onDisappearSync: { users, dismissed in
                        viewModel.syncSuggestions(from: users, dismissed: dismissed)
                    }
                )
                .environmentObject(badgeManager)
            }
        }
        .onDisappear {
            viewModel.markFriendsListSeen()
        }
    }

    // MARK: - Supporting

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text("friends")
                    .font(Constants.Fonts.s1)
                    .foregroundStyle(Constants.Colors.titleColor)
                Text("\(viewModel.friends.count) people")
                    .font(Constants.Fonts.labelMedium)
                    .foregroundStyle(Constants.Colors.grayPale)
            }
            Spacer()
            addButton
        }
    }

    private var addButton: some View {
        NavigationLink(value: "addFriends") {
            HStack {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "person.fill.badge.plus")
                        .font(.system(size: 24))
                        .foregroundStyle(Constants.Colors.white.opacity(0.9))
                    if badgeManager.hasNewFriendRequestIcon || badgeManager.hasAcceptedRequestIcon {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 8, height: 8)
                            .offset(x: 4, y: -4)
                    }
                }
                Text("add")
                    .font(Constants.Fonts.bodyBold)
                    .foregroundStyle(Constants.Colors.white)
            }
        }
    }

    private var groups: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("your groups")
                    .font(Constants.Fonts.h2)
                    .foregroundStyle(Constants.Colors.white.opacity(0.8))
                Spacer()
                if viewModel.groups.isEmpty {
                                createGroupButton
                            }
            }
            if viewModel.groups.isEmpty {
                emptyGroupsView
            } else {
                groupsSection
            }
        }
    }
    
    private var groupsSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(viewModel.groups) { group in
                    groupCard(group: group)
                }
                createGroupCard
            }
            .padding(.horizontal, 2)
        }
    }
    
    private var createGroupCard: some View {
        Button {
            showCreateGroup = true
        } label: {
            VStack(spacing: 12) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 24))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Constants.Colors.white)
                    .clipShape(Circle())
                VStack(spacing: 8) {
                    Text("new group")
                        .font(Constants.Fonts.bodyBold)
                        .foregroundStyle(Constants.Colors.white)
                    Text("limit who sees your plans")
                        .font(Constants.Fonts.labelLight)
                        .foregroundStyle(Constants.Colors.grayPale)
                }
            }
            .frame(width: 120)
                    .frame(maxHeight: .infinity)
                    .padding(12)
                    .glass()
                    .customShadow()
                    .contentShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var createGroupButton: some View {
        Button {
            showCreateGroup = true
        } label: {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 24))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Constants.Colors.white)
                .customShadow()
        }
    }

    private var suggestedSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("suggested")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.8))
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(viewModel.suggestedUsers) { suggested in
                        suggestedCard(suggested: suggested)
                    }
                    inviteCard
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private var friends: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            Text("your friends")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.8))
            if viewModel.isLoading {
                ProgressView()
                    .tint(Constants.Colors.white)
                    .padding(.top, 40)
                    .frame(maxWidth: .infinity)
            } else if viewModel.friends.isEmpty && viewModel.suggestedUsers.isEmpty {
                emptyFriendsViewButton
            } else if viewModel.friends.isEmpty {
                emptyFriendsView
            } else {
                friendList
            }
        }
        .alert("remove friend?", isPresented: $showRemoveAlert) {
            Button("remove", role: .destructive) {
                if let id = friendToRemove {
                    Task { await viewModel.removeFriend(userId: id) }
                }
            }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("this will remove them from your friends")
        }
    }

    private var friendList: some View {
        LazyVStack(spacing: 0) {
            ForEach(viewModel.friends) { friend in
                friendRow(friend: friend)
                    .padding(.vertical, 12)
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(Constants.Colors.white.opacity(0.3))
                            .frame(height: 0.5)
                    }
            }
        }
    }

    private var emptyGroupsView: some View {
        VStack(alignment: .center, spacing: 6) {
            Text("no groups yet 🤝")
                .font(Constants.Fonts.h3)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
            Text("create your first group to select who sees your plans")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var emptyFriendsView: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("no friends yet 👥")
                .font(Constants.Fonts.h3)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
            Text("add or invite your friends to start pulling up")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var emptyFriendsViewButton: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("no friends yet 👥")
                .font(Constants.Fonts.h3)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
            Text("add or invite your friends to start pulling up")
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
                .contentShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private func groupCard(group: GroupModel) -> some View {
        VStack(spacing: 12) {
            Group {
                if let imageUrl = group.imageUrl, let url = URL(string: imageUrl) {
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
            .frame(height: 100)
            .clipped()
            VStack(alignment: .leading, spacing: 6) {
                Text(group.name)
                    .font(Constants.Fonts.bodyBold)
                    .foregroundStyle(Constants.Colors.white)
                HStack {
                    StackedProfilesView(users: group.members.map { $0.user })
                    Text("\(group.members.count) members")
                        .font(Constants.Fonts.labelLight)
                        .foregroundStyle(Constants.Colors.grayPale)
                        .lineLimit(1)
                    Spacer()
                    if group.creator.id == NetworkManager.shared.currentUser?.id {
                        Button {
                            groupToEdit = group
                        } label: {
                            Image(systemName: "pencil")
                                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                                .font(.system(size: 14))
                        }
                    }
                }
                .fixedSize()
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 12)
        }
        .glass()
        .customShadow()
    }

    private func suggestedCard(suggested: SuggestedUser) -> some View {
        VStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                ProfileImageView(user: suggested.user, size: 80, tappable: true)
                Button {
                    viewModel.dismissSuggestion(userId: suggested.user.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Constants.Colors.white)
                        .padding(6)
                        .background(Color.black.opacity(0.4))
                        .clipShape(Circle())
                        .contentShape(Circle())
                }
                .offset(x: 6, y: -6)
            }
            VStack(spacing: 4) {
                VStack {
                    Text(suggested.user.name)
                        .font(Constants.Fonts.bodyBold)
                        .foregroundStyle(Constants.Colors.white)
                        .lineLimit(1)
                    Text("@\(suggested.user.username ?? "")")
                        .font(Constants.Fonts.labelBold)
                        .foregroundStyle(Constants.Colors.white.opacity(0.7))
                        .lineLimit(1)
                }
                Text("\(suggested.mutualCount) mutual\(suggested.mutualCount == 1 ? "" : "s")")
                    .font(Constants.Fonts.labelLight)
                    .foregroundStyle(Constants.Colors.grayPale)
            }
            Button {
                Task { await viewModel.handleSuggestedAction(userId: suggested.user.id) }
            } label: {
                Text(
                    viewModel.pendingRequests.contains { $0.requester?.id == suggested.user.id } ? "accept" :
                    viewModel.sentRequests.contains(suggested.user.id) ? "pending" : "add"
                )
                .font(Constants.Fonts.labelBold)
                .foregroundStyle(
                    viewModel.pendingRequests.contains { $0.requester?.id == suggested.user.id } ? Constants.Colors.coral :
                    viewModel.sentRequests.contains(suggested.user.id) ? Constants.Colors.white.opacity(0.5) : Constants.Colors.coral
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    Group {
                        if viewModel.pendingRequests.contains(where: { $0.requester?.id == suggested.user.id }) {
                            Constants.Colors.titleColor
                        } else if viewModel.sentRequests.contains(suggested.user.id) {
                            Constants.Colors.titleColor.opacity(0.1)
                        } else {
                            Constants.Colors.titleColor
                        }
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .contentShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(12)
        .frame(width: 140)
        .glass()
    }

    private func friendRow(friend: User) -> some View {
        HStack {
            ProfileImageView(user: friend, size: 32, tappable: true)
            VStack(alignment: .leading, spacing: 2) {
                Text(friend.name)
                    .font(Constants.Fonts.bodyBold)
                    .foregroundStyle(Constants.Colors.white)
                    .lineLimit(1)
                if let personalStreak = viewModel.friendPersonalStreaks[friend.id], personalStreak > 0 {
                    Text("🔥 \(personalStreak) day streak")
                        .font(Constants.Fonts.labelLight)
                        .foregroundStyle(Constants.Colors.grayPale)
                }
            }
            Spacer()
            if let streak = viewModel.friendStreaks[friend.id], streak > 0 {
                HStack(spacing: 4) {
                    Text("🔥").font(.system(size: 14))
                    Text("\(streak)")
                        .font(Constants.Fonts.labelBold)
                        .foregroundStyle(Constants.Colors.white)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Constants.Colors.white.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            if viewModel.newFriendIds.contains(friend.id) {
                Text("new")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Constants.Colors.white.opacity(0.8))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(5)
        .contextMenu {
                Button(role: .destructive) {
                    friendToRemove = friend.id
                    showRemoveAlert = true
                } label: {
                    Label("remove friend", systemImage: "person.fill.xmark")
                }
            }
    }

    private var inviteCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 36))
                .foregroundStyle(Constants.Colors.white)
                .frame(width: 80, height: 80)
                .background(Constants.Colors.white.opacity(0.15))
                .clipShape(Circle())
            VStack(spacing: 4) {
                VStack {
                    Text("invite")
                        .font(Constants.Fonts.bodyBold)
                        .foregroundStyle(Constants.Colors.white)
                    Text("your")
                        .font(Constants.Fonts.labelBold)
                        .foregroundStyle(Constants.Colors.white.opacity(0.7))
                }
                Text("friends")
                    .font(Constants.Fonts.labelLight)
                    .foregroundStyle(Constants.Colors.grayPale)
            }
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
                Text("invite")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Constants.Colors.titleColor)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .contentShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(12)
        .frame(width: 140)
        .glass()
    }
}

// MARK: - Previews

#Preview("Friends + Suggested") {
    let vm = FriendsViewModel()
    let jake = User.make(id: 1, name: "Jake Liu", username: "jakeliu")
    let ava  = User.make(id: 2, name: "Ava Martin", username: "avamartin")
    let riya = User.make(id: 3, name: "Riya Khan", username: "riyakhan")
    let tom  = User.make(id: 4, name: "Tom Nakamura", username: "tomnak")
    vm.friends = [jake, ava, riya, tom]
    vm.suggestedUsers = [
        SuggestedUser(user: User.make(id: 5, name: "Clara Lee", username: "claralee"), mutualCount: 3),
        SuggestedUser(user: User.make(id: 6, name: "Marco P", username: "marcop"), mutualCount: 1),
        SuggestedUser(user: User.make(id: 7, name: "Sara J", username: "saraj"), mutualCount: 0),
    ]
    vm.groups = [
        .make(id: 1, name: "Beach crew", creator: jake, members: [jake, ava, riya]),
        .make(id: 2, name: "Game night", creator: jake, members: [jake, tom]),
    ]
    vm.newFriendIds = [2]
    vm.friendStreaks = [1: 12, 3: 7]
    vm.friendPersonalStreaks = [1: 5, 3: 2]
    return FriendsView(viewModel: vm).environmentObject(BadgeManager())
}

#Preview("Friends Only") {
    let vm = FriendsViewModel()
    let jake = User.make(id: 1, name: "Jake Liu", username: "jakeliu")
    let ava  = User.make(id: 2, name: "Ava Martin", username: "avamartin")
    let riya = User.make(id: 3, name: "Riya Khan", username: "riyakhan")
    vm.friends = [jake, ava, riya]
    vm.suggestedUsers = []
    vm.groups = [.make(id: 1, name: "Beach crew", creator: jake, members: [jake, ava])]
    vm.friendStreaks = [1: 12]
    vm.friendPersonalStreaks = [1: 5]
    return FriendsView(viewModel: vm).environmentObject(BadgeManager())
}

#Preview("Suggested Only") {
    let vm = FriendsViewModel()
    vm.friends = []
    vm.groups = []
    vm.suggestedUsers = [
        SuggestedUser(user: User.make(id: 5, name: "Clara Lee", username: "claralee"), mutualCount: 3),
        SuggestedUser(user: User.make(id: 6, name: "Marco P", username: "marcop"), mutualCount: 1),
        SuggestedUser(user: User.make(id: 7, name: "Sara J", username: "saraj"), mutualCount: 0),
    ]
    return FriendsView(viewModel: vm).environmentObject(BadgeManager())
}

#Preview("Empty") {
    let vm = FriendsViewModel()
    vm.friends = []
    vm.suggestedUsers = []
    vm.groups = []
    return FriendsView(viewModel: vm).environmentObject(BadgeManager())
}

// MARK: - Preview Helpers

extension User {
    static func make(id: Int, name: String, username: String) -> User {
        User(id: id, email: "\(username)@example.com", username: username, name: name, profileImageUrl: nil)
    }
}

extension GroupModel {
    static func make(id: Int, name: String, creator: User, members: [User] = []) -> GroupModel {
        GroupModel(
            id: id, name: name, creator: creator,
            members: members.enumerated().map { GroupMember(id: $0.offset, user: $0.element) },
            imageUrl: nil, createdAt: "2025-01-01"
        )
    }
}
