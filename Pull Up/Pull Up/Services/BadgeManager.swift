//
//  BadgeManager.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/8/26.
//

import Foundation
import Combine

/// The badge manager for every badge across the app
class BadgeManager: ObservableObject {
    
    // MARK: - Properties
    
    @Published var newAttendeePostIds: Set<Int> = []
    @Published var recentlyUnlockedPostIds: Set<Int> = []
    @Published var newReactionPostIds: Set<Int> = []
    @Published var newAttendeeNonPlanPostIds: Set<Int> = []
    @Published var planWasCancelled = false
    @Published var hasNewPosts = false {
        didSet { UserDefaults.standard.set(hasNewPosts, forKey: "badge_hasNewPosts") }
    }
    @Published var hasNewFriendRequest = false {
        didSet { UserDefaults.standard.set(hasNewFriendRequest, forKey: "badge_hasNewFriendRequest") }
    }
    @Published var hasNewFriendRequestIcon = false {
        didSet { UserDefaults.standard.set(hasNewFriendRequestIcon, forKey: "badge_hasNewFriendRequestIcon") }
    }
    @Published var hasAcceptedRequest = false {
        didSet { UserDefaults.standard.set(hasAcceptedRequest, forKey: "badge_hasAcceptedRequest") }
    }
    @Published var hasAcceptedRequestIcon = false {
        didSet { UserDefaults.standard.set(hasAcceptedRequestIcon, forKey: "badge_hasAcceptedRequestIcon") }
    }
    @Published var hasNewInPlans = false {
        didSet { UserDefaults.standard.set(hasNewInPlans, forKey: "badge_hasNewInPlans") }
    }
    @Published var hasNewPullUpPhotos = false {
        didSet { UserDefaults.standard.set(hasNewPullUpPhotos, forKey: "badge_hasNewPullUpPhotos") }
    }
    @Published var hasNewFeedReactions = false {
        didSet { UserDefaults.standard.set(hasNewFeedReactions, forKey: "badge_hasNewFeedReactions") }
    }
    @Published var hasNewPulledUpReactions = false {
        didSet { UserDefaults.standard.set(hasNewPulledUpReactions, forKey: "badge_hasNewPulledUpReactions") }
    }
    private var seenAttendeePostIds = Set<Int>()
    private var plansWithNewAttendees = Set<Int>()
    private var cancellables = Set<AnyCancellable>()
    private var isViewingFeed = true
    private var isViewingPlans = false
    private var isViewingFriends = false
    private var isObserving = false
    private var isViewingAddFriends = false
    private var isViewingPulledUp = false
    private let lastSeenFeedKey = "lastSeenFeed"
    private let lastSeenFriendsKey = "lastSeenFriends"
    private let lastSeenAttendeesKey = "lastSeenAttendees"
    private let acceptedRequestsKey = "acceptedRequestIds"
    
    init() {
        hasNewPosts = UserDefaults.standard.bool(forKey: "badge_hasNewPosts")
        hasNewFriendRequest = UserDefaults.standard.bool(forKey: "badge_hasNewFriendRequest")
        hasNewFriendRequestIcon = UserDefaults.standard.bool(forKey: "badge_hasNewFriendRequestIcon")
        hasAcceptedRequest = UserDefaults.standard.bool(forKey: "badge_hasAcceptedRequest")
        hasAcceptedRequestIcon = UserDefaults.standard.bool(forKey: "badge_hasAcceptedRequestIcon")
        hasNewInPlans = UserDefaults.standard.bool(forKey: "badge_hasNewInPlans")
        hasNewPullUpPhotos = UserDefaults.standard.bool(forKey: "badge_hasNewPullUpPhotos")
        hasNewFeedReactions = UserDefaults.standard.bool(forKey: "badge_hasNewFeedReactions")
        hasNewPulledUpReactions = UserDefaults.standard.bool(forKey: "badge_hasNewPulledUpReactions")
    }
    
    // MARK: - Observe

    func observe(homeViewModel: HomeViewModel) {
        guard !isObserving else { return }
        isObserving = true
        var previousPostIds = Set<Int>()
        var previousAttendeeIds = [Int: Set<Int>]()
        var previousLockedStates = [Int: Bool]()
        var previousReactionIds = [Int: Set<Int>]()
        var initialLoadDone = false
        homeViewModel.$posts
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] posts in
                guard let self else { return }
                let currentUserId = NetworkManager.shared.currentUser?.id
                let attendeesAdded = posts.contains { post in
                    let currentAttendees = Set(post.attendees.map { $0.user.id })
                    let previous = previousAttendeeIds[post.id] ?? []
                    return !currentAttendees.subtracting(previous).isEmpty
                }
                if attendeesAdded {
                    self.checkNewAttendees(posts: posts)
                }
                let currentPostIds = Set(posts.map { $0.id })
                let newPostIds = currentPostIds.subtracting(previousPostIds)
                if !newPostIds.isEmpty {
                    let hasNewFromOthers = posts.filter { newPostIds.contains($0.id) }
                        .contains { $0.author.id != currentUserId }
                    if hasNewFromOthers && !self.isViewingFeed {
                        self.hasNewPosts = true
                    }
                }
                for post in posts {
                    if let wasLocked = previousLockedStates[post.id],
                       wasLocked == true && post.isLocked == false {
                        self.recentlyUnlockedPostIds.insert(post.id)
                        if !self.isViewingFeed {
                            self.hasNewPosts = true
                        }
                    }
                }
                for post in posts {
                    let currentAttendees = Set(post.attendees.map { $0.user.id })
                    previousAttendeeIds[post.id] = currentAttendees
                }
                for post in posts {
                    if post.author.id == currentUserId {
                        let currentReactions = Set(post.reactions.map { $0.id })
                        let previousReactions = previousReactionIds[post.id] ?? []
                        let newReactions = currentReactions.subtracting(previousReactions)
                        if !newReactions.isEmpty && initialLoadDone && !self.isViewingFeed {
                            self.hasNewPosts = true
                            self.hasNewFeedReactions = true
                        }
                        previousReactionIds[post.id] = currentReactions
                    }
                }
                let deletedPostIds = previousPostIds.subtracting(currentPostIds)
                for postId in deletedPostIds {
                    self.newAttendeePostIds.remove(postId)
                    self.newAttendeeNonPlanPostIds.remove(postId)
                    self.plansWithNewAttendees.remove(postId)
                    if self.plansWithNewAttendees.isEmpty {
                        self.hasNewInPlans = false
                    }
                }
                previousPostIds = currentPostIds
                for post in posts {
                    previousLockedStates[post.id] = post.isLocked
                }
                initialLoadDone = true
            }
            .store(in: &cancellables)
    }

    func observe(friendsViewModel: FriendsViewModel) {
        friendsViewModel.$pendingRequests
            .receive(on: DispatchQueue.main)
            .sink { [weak self] requests in
                self?.checkNewFriendRequests(requests: requests)
            }
            .store(in: &cancellables)
        friendsViewModel.$newFriendIds
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] ids in
                guard let self else { return }
                for id in ids {
                    if !friendsViewModel.acceptedByMeIds.contains(id) {
                        self.newFriendAccepted(userId: id)
                    }
                }
            }
            .store(in: &cancellables)
    }

    func observe(plansViewModel: PlansViewModel) {
        var previousAttendeeCounts = [Int: Int]()
        plansViewModel.$going
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] going in
                guard let self else { return }
                for post in going {
                    let previousCount = previousAttendeeCounts[post.id]
                    let currentCount = post.attendees.count
                    previousAttendeeCounts[post.id] = currentCount
                    if let prev = previousCount, currentCount > prev {
                            self.plansWithNewAttendees.insert(post.id)
                            self.hasNewInPlans = true
                    } else if let prev = previousCount, currentCount < prev {
                        self.plansWithNewAttendees.remove(post.id)
                        if self.plansWithNewAttendees.isEmpty {
                            self.hasNewInPlans = false
                        }
                    }
                }
            }
            .store(in: &cancellables)
        plansViewModel.$deletedPostIds
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] ids in
                guard let self else { return }
                if !ids.isEmpty {
                    self.planWasCancelled = true
                    self.hasNewInPlans = true
                }
            }
            .store(in: &cancellables)
    }
    
    func observe(pulledUpViewModel: PulledUpViewModel) {
        var previousPhotoIds = Set<Int>()
        var previousReactionIds = [Int: Set<Int>]()
        var initialLoadDone = false
        pulledUpViewModel.$photos
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] photos in
                guard let self else { return }
                let currentUserId = NetworkManager.shared.currentUser?.id
                let currentPhotoIds = Set(photos.map { $0.id })
                let newPhotoIds = currentPhotoIds.subtracting(previousPhotoIds)
                if !newPhotoIds.isEmpty && initialLoadDone {
                    self.hasNewPullUpPhotos = true
                }
                previousPhotoIds = currentPhotoIds
                for photo in photos {
                    if photo.author.id == currentUserId {
                        let currentReactions = Set(photo.reactions.map { $0.id })
                        let previousReactions = previousReactionIds[photo.id] ?? []
                        let newReactions = currentReactions.subtracting(previousReactions)
                        if !newReactions.isEmpty && initialLoadDone && !isViewingPulledUp {
                            self.hasNewPulledUpReactions = true
                        }
                        previousReactionIds[photo.id] = currentReactions
                    }
                }
                initialLoadDone = true
            }
            .store(in: &cancellables)
    }

    // MARK: - Feed

    func enteredFeed() {
        isViewingFeed = true
        hasNewPosts = false
        hasNewFeedReactions = false
    }

    func leftFeed() {
        isViewingFeed = false
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSeenFeedKey)
        recentlyUnlockedPostIds.removeAll()
    }
    
    func markFeedSeen() {
        hasNewPosts = false
    }

    func isNewPost(_ post: Post) -> Bool {
        let lastSeen = UserDefaults.standard.double(forKey: lastSeenFeedKey)
        let lastSeenDate = Date(timeIntervalSince1970: lastSeen)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: post.createdAt) else { return false }
        let currentUserId = NetworkManager.shared.currentUser?.id
        let isNew = date > lastSeenDate && post.author.id != currentUserId
        let isRecentlyUnlocked = recentlyUnlockedPostIds.contains(post.id) && post.author.id != currentUserId
        return isNew || isRecentlyUnlocked
    }
    
    func markReactionSeen(postId: Int) {
        newReactionPostIds.remove(postId)
        if newReactionPostIds.isEmpty {
            hasNewPosts = false
        }
    }
    
    func markAllPostsSeen() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSeenFeedKey)
        recentlyUnlockedPostIds.removeAll()
    }

    // MARK: - Plans

    func enteredPlans() {
        isViewingPlans = true
    }

    func leftPlans() {
        isViewingPlans = false
    }

    // MARK: - Friends

    func checkNewFriendRequests(requests: [FriendRequest]) {
        let lastSeen = UserDefaults.standard.double(forKey: lastSeenFriendsKey)
        let lastSeenDate = Date(timeIntervalSince1970: lastSeen)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let hasNew = requests.contains { request in
            guard let date = formatter.date(from: request.createdAt) else { return false }
            return date > lastSeenDate
        }
        hasNewFriendRequestIcon = hasNew && !isViewingAddFriends
        hasNewFriendRequest = hasNew && !isViewingFriends
    }

    func markFriendsSeen() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSeenFriendsKey)
        hasNewFriendRequest = false
        hasNewFriendRequestIcon = false
    }
    
    func newFriendAccepted(userId: Int) {
        var ids = UserDefaults.standard.array(forKey: acceptedRequestsKey) as? [Int] ?? []
        ids.append(userId)
        UserDefaults.standard.set(ids, forKey: acceptedRequestsKey)
        hasAcceptedRequestIcon = true
        if !isViewingFriends {
            hasAcceptedRequest = true
        }
    }

    func pendingAcceptedIds() -> [Int] {
        return UserDefaults.standard.array(forKey: acceptedRequestsKey) as? [Int] ?? []
    }

    func markAcceptedRequestSeen() {
        UserDefaults.standard.removeObject(forKey: acceptedRequestsKey)
        hasAcceptedRequest = false
        hasAcceptedRequestIcon = false
    }
    
    func enteredFriends() {
        isViewingFriends = true
        hasNewFriendRequest = false
    }
    
    func leftFriends() {
        isViewingFriends = false
    }
    
    func enteredAddFriends() {
        isViewingAddFriends = true
        hasNewFriendRequestIcon = false  
        hasAcceptedRequestIcon = false
    }

    func leftAddFriends() {
        isViewingAddFriends = false
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSeenFriendsKey)
        hasNewFriendRequestIcon = false
        hasNewFriendRequest = false
    }

    // MARK: - Attendees

    func checkNewAttendees(posts: [Post]) {
        let lastSeenDict = UserDefaults.standard.dictionary(forKey: lastSeenAttendeesKey) as? [String: Double] ?? [:]
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let currentUserId = NetworkManager.shared.currentUser?.id
        var newIds = Set<Int>()
        var nonPlanIds = Set<Int>()
        for post in posts {
            let lastSeen = lastSeenDict["\(post.id)"] ?? 0
            let lastSeenDate = Date(timeIntervalSince1970: lastSeen)
            let hasNew = post.attendees.contains { attendee in
                guard attendee.user.id != currentUserId else { return false }
                guard let date = formatter.date(from: attendee.createdAt) else { return false }
                return date > lastSeenDate
            }
            if hasNew {
                let currentUserIsDone = post.attendees.first(where: { $0.user.id == currentUserId })?.isDone == true
                let currentUserIsAttendee = Set(post.attendees.map { $0.user.id }).contains(currentUserId ?? -1)
                if !currentUserIsDone {
                    newIds.insert(post.id)
                    if post.author.id != currentUserId && !currentUserIsAttendee && lastSeen > 0 {
                        nonPlanIds.insert(post.id)
                    }
                }
            }
        }
        newAttendeePostIds = newIds
        newAttendeeNonPlanPostIds = nonPlanIds
    }

    func markAttendeesSeen(postId: Int) {
        var dict = UserDefaults.standard.dictionary(forKey: lastSeenAttendeesKey) as? [String: Double] ?? [:]
        dict["\(postId)"] = Date().timeIntervalSince1970
        UserDefaults.standard.set(dict, forKey: lastSeenAttendeesKey)
        newAttendeePostIds.remove(postId)
        newAttendeeNonPlanPostIds.remove(postId)
        plansWithNewAttendees.remove(postId)
        if plansWithNewAttendees.isEmpty {
            hasNewInPlans = false
        }
    }
    
    func isNewAttendee(_ attendee: Attendee, postId: Int, lastSeenDate: Date) -> Bool {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: attendee.createdAt) else {
            return false
        }
        let currentUserId = NetworkManager.shared.currentUser?.id
        return date > lastSeenDate && attendee.user.id != currentUserId
    }
    
    // MARK: - Pulled Up
    
    func enteredPulledUp() {
        isViewingPulledUp = true
        hasNewPullUpPhotos = false
        hasNewPulledUpReactions = false
    }
    
    func leftPulledUp() {
        isViewingPulledUp = false
    }
}
