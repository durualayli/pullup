//
//  AddFriendsViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/5/26.
//

import Foundation
import Combine

/// The view model for AddFriendsView
@MainActor
class AddFriendsViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var searchResults: [SuggestedUser] = []
    @Published var pendingRequests: [FriendRequest] = []
    @Published var sentFriendRequests: [FriendRequest] = []
    @Published var suggestedUsers: [SuggestedUser] = []
    @Published var sentRequests: Set<Int> = []
    @Published var dismissedSuggestions: Set<Int> = []
    @Published var errorMessage: String?
    @Published var recentlyAccepted: [User] = []
    @Published var blockedIds: Set<Int> = []
    private var isFetchingSuggested = false
    private var isFillingGap = false
    
    init(initialSuggestedUsers: [SuggestedUser] = []) {
        let dismissed = UserDefaults.standard.array(forKey: "dismissedSuggestions") as? [Int] ?? []
        dismissedSuggestions = Set(dismissed)
        suggestedUsers = initialSuggestedUsers.filter { !dismissedSuggestions.contains($0.user.id) }
        setupSocketListeners()
    }
    
    // MARK: - Socket

    private func setupSocketListeners() {
        SocketService.shared.onFriendRequestAccepted { [weak self] friendDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: friendDict)
                let newFriend = try JSONDecoder().decode(User.self, from: data)
                if newFriend.id == NetworkManager.shared.currentUser?.id { return }
                self.recentlyAccepted.append(newFriend)
                self.suggestedUsers.removeAll { $0.user.id == newFriend.id }
                self.searchResults.removeAll { $0.user.id == newFriend.id }
                self.sentRequests.insert(newFriend.id)
                self.sentFriendRequests.removeAll { $0.receiver?.id == newFriend.id }
            } catch {
            }
        }
        
        SocketService.shared.onFriendRequestCancelled { [weak self] fromUserId in
            guard let self else { return }
            self.pendingRequests.removeAll { $0.requester?.id == fromUserId }
        }
        
        SocketService.shared.onNewFriendRequest { [weak self] in
            guard let self else { return }
            Task { await self.fetchPending() }
        }
        
        SocketService.shared.onFriendRemoved { [weak self] userId in
            guard let self else { return }
            self.dismissedSuggestions.remove(userId)
            UserDefaults.standard.set(Array(self.dismissedSuggestions), forKey: "dismissedSuggestions")
            Task { await self.fetchSuggested() }
        }
        
        SocketService.shared.onFriendRequestSent { [weak self] receiverDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: receiverDict)
                let receiver = try JSONDecoder().decode(User.self, from: data)
                let newRequest = FriendRequest(
                    id: Int(Date().timeIntervalSince1970),
                    requester: NetworkManager.shared.currentUser,
                    receiver: receiver,
                    status: "pending",
                    createdAt: ISO8601DateFormatter().string(from: Date())
                )
                self.sentFriendRequests.insert(newRequest, at: 0)
                self.sentRequests.insert(receiver.id)
            } catch {
            }
        }
        
        SocketService.shared.onFriendRequestDeclined { [weak self] userId in
            guard let self else { return }
            self.sentFriendRequests.removeAll { $0.receiver?.id == userId }
            self.sentRequests.remove(userId)
            self.dismissedSuggestions.remove(userId)
            UserDefaults.standard.set(Array(self.dismissedSuggestions), forKey: "dismissedSuggestions")
            Task { await self.fetchSuggested() }
        }
        
        SocketService.shared.onAccountDeleted { [weak self] userId in
            guard let self else { return }
            self.suggestedUsers.removeAll { $0.user.id == userId }
            Task { await self.fetchSuggested() }
        }
    }
    
    // MARK: - Fetch
    
    func fetchPending() async {
        do {
            pendingRequests = try await NetworkManager.shared.fetchPendingRequests()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func fetchSent() async {
        do {
            sentFriendRequests = try await NetworkManager.shared.fetchSentRequests()
            sentFriendRequests.forEach { request in
                if let receiverId = request.receiver?.id {
                    sentRequests.insert(receiverId)
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func dismissSuggestion(userId: Int) {
        dismissedSuggestions.insert(userId)
        suggestedUsers.removeAll { $0.user.id == userId }
        UserDefaults.standard.set(Array(dismissedSuggestions), forKey: "dismissedSuggestions")
        Task {
            await fillSuggestedGap()
        }
    }
    
    func fetchSuggested() async {
        guard !isFetchingSuggested else { return }
        isFetchingSuggested = true
        defer { isFetchingSuggested = false }
        do {
            let all = try await NetworkManager.shared.fetchSuggestedUsers()
            let friendIds = Set((try? await NetworkManager.shared.fetchFriends())?.map { $0.id } ?? [])
            suggestedUsers = all.filter {
                !dismissedSuggestions.contains($0.user.id) && !friendIds.contains($0.user.id)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        await fillSuggestedGap()
    }
    
    func fillSuggestedGap() async {
        guard !isFillingGap, suggestedUsers.count < 20 else { return }
        isFillingGap = true
        defer { isFillingGap = false }
        do {
            let existingIds = Set(suggestedUsers.map { $0.user.id })
            let excludeIds = dismissedSuggestions.union(existingIds)
            let all = try await NetworkManager.shared.fetchSuggestedUsers(excludeIds: excludeIds)
            let needed = 20 - suggestedUsers.count
            suggestedUsers.append(contentsOf: all.prefix(needed))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    // MARK: - Activities

    func searchUsers(query: String) async {
        guard query.count > 1 else { searchResults = []; return }
        do {
            let results = try await NetworkManager.shared.searchUsers(query: query)
            let friendIds = Set((try? await NetworkManager.shared.fetchFriends())?.map { $0.id } ?? [])
            searchResults = results.filter {
                $0.user.id != NetworkManager.shared.currentUser?.id && !friendIds.contains($0.user.id)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func sendRequest(userId: Int) async {
        do {
            try await NetworkManager.shared.sendFriendRequest(userId: userId)
            sentRequests.insert(userId)
            suggestedUsers.removeAll { $0.user.id == userId }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func acceptRequest(friendshipId: Int) async -> User? {
        do {
            let newFriend = try await NetworkManager.shared.acceptFriendRequest(friendshipId: friendshipId)
            pendingRequests.removeAll { $0.id == friendshipId }
            suggestedUsers.removeAll { $0.user.id == newFriend.id }
            searchResults.removeAll { $0.user.id == newFriend.id }
            return newFriend
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
    
    func loadAcceptedFriends(ids: [Int]) async {
        guard !ids.isEmpty else { return }
        do {
            let allFriends = try await NetworkManager.shared.fetchFriends()
            recentlyAccepted = allFriends.filter { ids.contains($0.id) }
        } catch {}
    }
    
    func cancelRequest(userId: Int) async {
        do {
            try await NetworkManager.shared.cancelFriendRequest(userId: userId)
            sentRequests.remove(userId)
            let cancelledUser = sentFriendRequests.first { $0.receiver?.id == userId }?.receiver
            sentFriendRequests.removeAll { $0.receiver?.id == userId }
            if let user = cancelledUser {
                let suggestedUser = SuggestedUser(user: user, mutualCount: 0)
                if !suggestedUsers.contains(where: { $0.user.id == userId }) {
                    suggestedUsers.insert(suggestedUser, at: 0)
                }
            }
            dismissedSuggestions.remove(userId)
            UserDefaults.standard.set(Array(dismissedSuggestions), forKey: "dismissedSuggestions")
            await fetchSuggested() // refresh in background
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func handleSuggestedAction(userId: Int, onFriendAdded: ((User) -> Void)? = nil) async {
        if let request = pendingRequests.first(where: { $0.requester?.id == userId }) {
            if let newFriend = await acceptRequest(friendshipId: request.id) {
                onFriendAdded?(newFriend)
            }
        } else if sentRequests.contains(userId) {
            await cancelRequest(userId: userId)
        } else {
            await sendRequest(userId: userId)
        }
    }
    
    func declineRequest(friendshipId: Int, requesterId: Int) async {
        do {
            try await NetworkManager.shared.declineFriendRequest(friendshipId: friendshipId)
            pendingRequests.removeAll { $0.id == friendshipId }
            dismissedSuggestions.remove(requesterId)
            UserDefaults.standard.set(Array(dismissedSuggestions), forKey: "dismissedSuggestions")
            await fetchSuggested()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func loadBlockedUsers() async {
        let blocked = (try? await NetworkManager.shared.fetchBlockedUsers()) ?? []
        blockedIds = Set(blocked.map { $0.id })
    }

    func blockUser(userId: Int) async {
        do {
            try await NetworkManager.shared.blockUser(userId: userId)
            blockedIds.insert(userId)
            suggestedUsers.removeAll { $0.user.id == userId }
            searchResults.removeAll { $0.user.id == userId }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func unblockUser(userId: Int) async {
        do {
            try await NetworkManager.shared.unblockUser(userId: userId)
            blockedIds.remove(userId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
