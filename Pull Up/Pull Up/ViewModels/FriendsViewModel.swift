//
//  FriendsViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/5/26.
//

import Foundation
import Combine
import UIKit

/// The view model for FriendsView
@MainActor
class FriendsViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var friends: [User] = []
    @Published var groups: [GroupModel] = []
    @Published var pendingRequests: [FriendRequest] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var newFriendIds: Set<Int> = []
    @Published var suggestedUsers: [SuggestedUser] = []
    @Published var friendStreaks: [Int: Int] = [:]
    @Published var personalStreak: Int = 0
    @Published var friendPersonalStreaks: [Int: Int] = [:]
    @Published var sentRequests: Set<Int> = []
    @Published var acceptedByMeIds: Set<Int> = []
    @Published var isInitialLoad = true
    private var isFetchingSuggested = false
    private var isFillingGap = false
    @Published var dismissedSuggestions: Set<Int> = {
        let dismissed = UserDefaults.standard.array(forKey: "dismissedSuggestions") as? [Int] ?? []
        return Set(dismissed)
    }()
    private let lastSeenFriendsListKey = "lastSeenFriendsList"
    
    init() {
        setupSocketListeners()
    }
    
    // MARK: - Socket
    
    private func setupSocketListeners() {
        SocketService.shared.onNewFriendRequest { [weak self] in
            Task { [weak self] in await self?.fetchPendingOnly() }
        }
        
        SocketService.shared.onRemovedFromGroup { [weak self] _ in
            Task { [weak self] in await self?.fetchFriends() }
        }
        
        SocketService.shared.onAddedToGroup { [weak self] _, posts in
            Task { [weak self] in await self?.fetchFriends() }
        }
        
        SocketService.shared.onFriendRequestAccepted { [weak self] friendDict in
            guard let self else { return }
            if let data = try? JSONSerialization.data(withJSONObject: friendDict),
               let newFriend = try? JSONDecoder().decode(User.self, from: data) {
                self.friends.insert(newFriend, at: 0)
                self.newFriendIds.insert(newFriend.id)
                self.suggestedUsers.removeAll { $0.user.id == newFriend.id }
            }
        }
        
        SocketService.shared.onFriendRemoved { [weak self] userId in
            guard let self else { return }
            self.friends.removeAll { $0.id == userId }
            self.dismissedSuggestions.remove(userId)
            UserDefaults.standard.set(Array(self.dismissedSuggestions), forKey: "dismissedSuggestions")
            Task { await self.fetchSuggested(excludingFriendId: userId) }
        }
        
        SocketService.shared.onFriendRequestDeclined { [weak self] userId in
            guard let self else { return }
            self.sentRequests.remove(userId)
            self.dismissedSuggestions.remove(userId)
            UserDefaults.standard.set(Array(self.dismissedSuggestions), forKey: "dismissedSuggestions")
            Task { await self.fetchSuggested() }
        }
        
        SocketService.shared.onFriendRequestCancelled { [weak self] fromUserId in
            guard let self else { return }
            self.pendingRequests.removeAll { $0.requester?.id == fromUserId }
        }
        
        SocketService.shared.onAccountDeleted { [weak self] userId in
            guard let self else { return }
            self.suggestedUsers.removeAll { $0.user.id == userId }
            Task { await self.fetchSuggested() }
        }
    }
    
    // MARK: - Fetch
    
    func fetchFriends() async {
        if isInitialLoad {
            isLoading = true
        }
        do {
            async let friendsResult = NetworkManager.shared.fetchFriends()
            async let groupsResult = NetworkManager.shared.fetchGroups()
            async let pendingResult = NetworkManager.shared.fetchPendingRequests()
            async let sentResult = NetworkManager.shared.fetchSentRequests()
            
            let (fetchedFriends, fetchedGroups, fetchedPending, fetchedSent) = try await (friendsResult, groupsResult, pendingResult, sentResult)
            
            friends = fetchedFriends
            groups = fetchedGroups
            pendingRequests = fetchedPending
            sentRequests = Set(fetchedSent.compactMap { $0.receiver?.id })
            
            async let personal: () = fetchPersonalStreak()
            async let streaks: () = fetchFriendStreaks()
            async let suggested: () = fetchSuggested()
            _ = await (personal, streaks, suggested)
            
            markFriendsListSeen()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
        isInitialLoad = false
    }
    
    func fetchSuggested(excludingFriendId: Int? = nil) async {
        guard !isFetchingSuggested else { return }
        isFetchingSuggested = true
        defer { isFetchingSuggested = false }
        do {
            let all = try await NetworkManager.shared.fetchSuggestedUsers()
            var friendIds = Set(friends.map { $0.id })
            if let excludeId = excludingFriendId {
                friendIds.remove(excludeId)
            }
            suggestedUsers = all.filter {
                !dismissedSuggestions.contains($0.user.id) && !friendIds.contains($0.user.id)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        await fillSuggestedGap()
    }
    
    func fetchPersonalStreak() async {
        do {
            personalStreak = try await NetworkManager.shared.fetchPersonalStreak()
        } catch {
        }
    }
    
    func fetchFriendStreaks() async {
        await withTaskGroup(of: (Int, Int, Int).self) { group in
            for friend in friends {
                group.addTask {
                    async let friendStreak = (try? NetworkManager.shared.fetchFriendStreak(friendId: friend.id)) ?? 0
                    async let personalStreakResult = (try? NetworkManager.shared.fetchFriendPersonalStreak(userId: friend.id))
                    let (fs, personalResult) = await (friendStreak, personalStreakResult)
                    let ps = personalResult?.streak ?? 0
                    return (friend.id, fs, ps)
                }
            }
            for await (friendId, fs, ps) in group {
                friendStreaks[friendId] = fs
                friendPersonalStreaks[friendId] = ps
            }
        }
    }
    
    func fetchPendingOnly() async {
        do {
            pendingRequests = try await NetworkManager.shared.fetchPendingRequests()
        } catch {}
    }
    
    // MARK: - Groups
    
    func deleteGroup(groupId: Int) async {
        groups.removeAll { $0.id == groupId }
        do {
            try await NetworkManager.shared.deleteGroup(groupId: groupId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchFriends()
        }
    }
    
    func updateGroup(_ group: GroupModel, name: String, imageUrl: String?) async {
        do {
            let updated = try await NetworkManager.shared.updateGroup(
                groupId: group.id,
                name: name,
                imageUrl: imageUrl
            )
            if let index = groups.firstIndex(where: { $0.id == group.id }) {
                groups[index] = updated
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func addMember(groupId: Int, userId: Int) async {
        do {
            try await NetworkManager.shared.addGroupMember(groupId: groupId, userId: userId)
            await fetchFriends()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func removeMember(groupId: Int, userId: Int) async {
        do {
            try await NetworkManager.shared.removeGroupMember(groupId: groupId, userId: userId)
            if let groupIndex = groups.firstIndex(where: { $0.id == groupId }) {
                groups[groupIndex] = GroupModel(
                    id: groups[groupIndex].id,
                    name: groups[groupIndex].name,
                    creator: groups[groupIndex].creator,
                    members: groups[groupIndex].members.filter { $0.user.id != userId },
                    imageUrl: groups[groupIndex].imageUrl,
                    createdAt: groups[groupIndex].createdAt
                )
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func saveGroup(
        _ group: GroupModel,
        name: String,
        selectedImage: UIImage?,
        currentMemberIds: Set<Int>
    ) async {
        var imageUrl: String? = group.imageUrl
        if let selectedImage,
           let imageData = selectedImage.jpegData(compressionQuality: 0.6) {
            imageUrl = try? await NetworkManager.shared.uploadImage(imageData, folder: "groups")
        }
        let originalIds = Set(group.members.map { $0.user.id })
        let toAdd = currentMemberIds.subtracting(originalIds)
        let toRemove = originalIds.subtracting(currentMemberIds)
            .filter { $0 != NetworkManager.shared.currentUser?.id }
        for userId in toAdd {
            await addMember(groupId: group.id, userId: userId)
        }
        for userId in toRemove {
            await removeMember(groupId: group.id, userId: userId)
        }
        await updateGroup(group, name: name, imageUrl: imageUrl)
    }
    
    // MARK: - Friends
    
    func isNewFriend(_ userId: Int) -> Bool {
        newFriendIds.contains(userId)
    }
    
    func markFriendsListSeen() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSeenFriendsListKey)
        newFriendIds.removeAll()
    }
    
    func removeFriend(userId: Int) async {
        friends.removeAll { $0.id == userId }
        dismissedSuggestions.remove(userId)
        UserDefaults.standard.set(Array(dismissedSuggestions), forKey: "dismissedSuggestions")
        do {
            try await NetworkManager.shared.removeFriend(userId: userId)
            await fetchSuggested(excludingFriendId: userId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchFriends()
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
    
    func fillSuggestedGap() async {
        guard !isFillingGap, suggestedUsers.count < 20 else { return }
        isFillingGap = true
        defer { isFillingGap = false }
        do {
            let friendIds = Set(friends.map { $0.id })
            let existingIds = Set(suggestedUsers.map { $0.user.id })
            let excludeIds = dismissedSuggestions.union(friendIds).union(existingIds)
            let all = try await NetworkManager.shared.fetchSuggestedUsers(excludeIds: excludeIds)
            let needed = 20 - suggestedUsers.count
            suggestedUsers.append(contentsOf: all.prefix(needed))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func handleSuggestedAction(userId: Int) async {
        if let request = pendingRequests.first(where: { $0.requester?.id == userId }) {
            do {
                let newFriend = try await NetworkManager.shared.acceptFriendRequest(friendshipId: request.id)
                pendingRequests.removeAll { $0.id == request.id }
                friends.insert(newFriend, at: 0)
                newFriendIds.insert(newFriend.id)
                acceptedByMeIds.insert(newFriend.id)
                await fetchSuggested(excludingFriendId: newFriend.id)
            } catch {
                errorMessage = error.localizedDescription
            }
        } else if sentRequests.contains(userId) {
            await cancelSentRequest(userId: userId)
        } else {
            do {
                try await NetworkManager.shared.sendFriendRequest(userId: userId)
                sentRequests.insert(userId)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
    
    func syncSuggestions(from users: [SuggestedUser], dismissed: Set<Int>) {
        suggestedUsers = users
        dismissedSuggestions = dismissed
        UserDefaults.standard.set(Array(dismissed), forKey: "dismissedSuggestions")
    }
    
    func cancelSentRequest(userId: Int) async {
        do {
            try await NetworkManager.shared.cancelFriendRequest(userId: userId)
            sentRequests.remove(userId)
            dismissedSuggestions.remove(userId)
            UserDefaults.standard.set(Array(dismissedSuggestions), forKey: "dismissedSuggestions")
            await fetchSuggested()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
