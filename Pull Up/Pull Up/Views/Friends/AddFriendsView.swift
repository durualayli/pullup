//
//  AddFriendsView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/5/26.
//

import SwiftUI

/// The main view for adding friends
struct AddFriendsView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var badgeManager: BadgeManager
    @StateObject private var viewModel: AddFriendsViewModel
    @State private var searchText = ""
    @State private var reportTarget: ReportTarget? = nil
    var onFriendAdded: ((User) -> Void)? = nil
    var onDisappearSync: (([SuggestedUser], Set<Int>) -> Void)? = nil
    
    init(initialSuggestedUsers: [SuggestedUser] = [], onFriendAdded: ((User) -> Void)? = nil,
         onDisappearSync: (([SuggestedUser], Set<Int>) -> Void)? = nil) {
        self.onFriendAdded = onFriendAdded
        self.onDisappearSync = onDisappearSync
        _viewModel = StateObject(wrappedValue: AddFriendsViewModel(initialSuggestedUsers: initialSuggestedUsers))
    }

    // MARK: - UI

    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                header
                searchBar
                inviteButton
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if !viewModel.searchResults.isEmpty && !searchText.isEmpty { searchResults }
                        if !viewModel.suggestedUsers.isEmpty && searchText.isEmpty { suggestedSection }
                        if !viewModel.recentlyAccepted.isEmpty && searchText.isEmpty { acceptedSection }
                        if !viewModel.pendingRequests.isEmpty { requestsSection }
                        if !viewModel.sentFriendRequests.isEmpty { pendingSection }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .navigationBarBackButtonHidden(true)
        .task {
            badgeManager.enteredAddFriends()
            let acceptedIds = badgeManager.pendingAcceptedIds()
            async let pending: () = viewModel.fetchPending()
            async let sent: () = viewModel.fetchSent()
            async let accepted: () = viewModel.loadAcceptedFriends(ids: acceptedIds)
            if viewModel.suggestedUsers.isEmpty {
                await viewModel.fetchSuggested()
            }
            _ = await (pending, sent, accepted)
            badgeManager.markFriendsSeen()
        }
        .task {
            await viewModel.loadBlockedUsers()
        }
        .sheet(item: $reportTarget) { target in
            ReportView(targetType: target.type, targetId: target.id)
                .presentationBackground(Constants.Colors.coral)
        }
        .onDisappear {
            badgeManager.leftAddFriends()
            badgeManager.markAcceptedRequestSeen()
            onDisappearSync?(viewModel.suggestedUsers, viewModel.dismissedSuggestions)
        }
    }

    // MARK: - Supporting

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Constants.Colors.titleColor)
            }
            Text("add friends")
                .font(Constants.Fonts.s1)
                .foregroundStyle(Constants.Colors.titleColor)
        }
    }

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
            TextField("", text: $searchText, prompt: Text("search by username")
                .foregroundStyle(Constants.Colors.white.opacity(0.5)))
                .foregroundStyle(Constants.Colors.white)
                .autocapitalization(.none)
                .onChange(of: searchText) { _, new in
                    Task {
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        if searchText == new {
                            await viewModel.searchUsers(query: new)
                        }
                    }
                }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Constants.Colors.white.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var inviteButton: some View {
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
                    .foregroundStyle(Constants.Colors.white)
                Text("invite your friends")
                    .font(Constants.Fonts.bodyBold)
                    .foregroundStyle(Constants.Colors.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(Constants.Colors.white.opacity(0.5))
                    .font(.system(size: 14))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Constants.Colors.white.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var searchResults: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            Text("results")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.8))
            ForEach(viewModel.searchResults) { suggested in
                HStack {
                    ProfileImageView(user: suggested.user, size: 32, tappable: true)
                    VStack(alignment: .leading) {
                        Text(suggested.user.name)
                            .font(Constants.Fonts.bodyBold)
                            .foregroundStyle(Constants.Colors.white)
                        HStack(spacing: 4) {
                            Text("@\(suggested.user.username ?? "")")
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    Menu {
                        if
                            viewModel.blockedIds.contains(suggested.user.id) {
                            Button("unblock") {
                                Task { await
                                    viewModel.unblockUser(userId: suggested.user.id)
                                }
                            }
                        } else {
                            Button("report", role: .destructive) {
                                reportTarget = ReportTarget(id: suggested.user.id, type: "user")
                            }
                            Button("block", role: .destructive) {
                                Task { await viewModel.blockUser(userId: suggested.user.id) }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundStyle(Constants.Colors.white.opacity(0.7))
                    }
                    searchResultButton(for: suggested)
                }
            }
        }
    }

    private func searchResultButton(for suggested: SuggestedUser) -> some View {
        Button {
            Task {
                if let request = viewModel.pendingRequests.first(where: { $0.requester?.id == suggested.user.id }) {
                    if let newFriend = await viewModel.acceptRequest(friendshipId: request.id) {
                        onFriendAdded?(newFriend)
                    }
                } else if viewModel.sentRequests.contains(suggested.user.id) {
                    await viewModel.cancelRequest(userId: suggested.user.id)
                } else {
                    await viewModel.sendRequest(userId: suggested.user.id)
                }
            }
        } label: {
            Text(
                viewModel.pendingRequests.contains { $0.requester?.id == suggested.user.id } ? "accept" :
                viewModel.sentRequests.contains(suggested.user.id) ? "pending" : "add"
            )
            .font(Constants.Fonts.bodySemibold)
            .foregroundStyle(
                viewModel.pendingRequests.contains { $0.requester?.id == suggested.user.id } ? Constants.Colors.coral :
                viewModel.sentRequests.contains(suggested.user.id) ? Constants.Colors.white.opacity(0.5) : Constants.Colors.coral
            )
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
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
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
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
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private var acceptedSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("accepted")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.8))
            ForEach(viewModel.recentlyAccepted) { user in
                HStack {
                    ProfileImageView(user: user, size: 32, tappable: true)
                    VStack(alignment: .leading) {
                        Text(user.name)
                            .font(Constants.Fonts.bodyBold)
                            .foregroundStyle(Constants.Colors.white)
                            .lineLimit(1)
                        Text("accepted your friend request ✓")
                            .font(Constants.Fonts.labelLight)
                            .foregroundStyle(Constants.Colors.grayPale)
                    }
                    Spacer()
                }
            }
        }
    }

    private var requestsSection: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            Text("requests")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.8))
            ForEach(viewModel.pendingRequests) { request in
                if let requester = request.requester {
                    HStack {
                        ProfileImageView(user: requester, size: 32, tappable: true)
                        VStack (alignment: .leading) {
                            Text(requester.name)
                                .font(Constants.Fonts.bodyBold)
                                .foregroundStyle(Constants.Colors.white)
                                .lineLimit(1)
                            Text("@\(requester.username ?? "")")
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button {
                            Task { await viewModel.declineRequest(friendshipId: request.id, requesterId: requester.id) }
                        } label: {
                            Text("decline")
                                .font(Constants.Fonts.bodySemibold)
                                .foregroundStyle(Constants.Colors.white.opacity(0.5))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Constants.Colors.titleColor.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .contentShape(RoundedRectangle(cornerRadius: 8))
                        }
                        Button {
                            Task {
                                if let newFriend = await viewModel.acceptRequest(friendshipId: request.id) {
                                    onFriendAdded?(newFriend)
                                }
                            }
                        } label: {
                            Text("accept")
                                .font(Constants.Fonts.bodySemibold)
                                .foregroundStyle(Constants.Colors.coral)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Constants.Colors.titleColor)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .contentShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
    }

    private var pendingSection: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            Text("pending")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.8))
            ForEach(viewModel.sentFriendRequests) { request in
                if let receiver = request.receiver {
                    HStack {
                        ProfileImageView(user: receiver, size: 32, tappable: true)
                        VStack(alignment: .leading) {
                            Text(receiver.name)
                                .font(Constants.Fonts.bodyBold)
                                .foregroundStyle(Constants.Colors.white)
                                .lineLimit(1)
                            Text("@\(receiver.username ?? "")")
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button {
                            Task { await viewModel.cancelRequest(userId: receiver.id) }
                        } label: {
                            Text("pending")
                                .font(Constants.Fonts.bodySemibold)
                                .foregroundStyle(Constants.Colors.white.opacity(0.5))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Constants.Colors.titleColor.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .contentShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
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
                        .font(Constants.Fonts.labelSemibold)
                        .foregroundStyle(Constants.Colors.white.opacity(0.7))
                        .lineLimit(1)
                }
                Text("\(suggested.mutualCount) mutual\(suggested.mutualCount == 1 ? "" : "s")")
                    .font(Constants.Fonts.labelLight)
                    .foregroundStyle(Constants.Colors.grayPale)
            }
            Button {
                Task { await viewModel.handleSuggestedAction(userId: suggested.user.id, onFriendAdded: onFriendAdded) }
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
}

// MARK: - Previews

#Preview("Default") {
    NavigationStack {
        AddFriendsView()
            .environmentObject(BadgeManager())
    }
}
