//
//  SocketService.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/8/26.
//

import Foundation
import SocketIO
import Combine

/// The socket service for managing all socket events across the app
class SocketService: ObservableObject {
    
    // MARK: - Properties
    
    static let shared = SocketService()
    private var newAttendeeHandlers: [(Int, [String: Any]) -> Void] = []
    private var newPostHandlers: [([String: Any]) -> Void] = []
    private var attendeeLeftHandlers: [(Int, Int) -> Void] = []
    private var postDeletedHandlers: [(Int) -> Void] = []
    private var postLockedHandlers: [(Int) -> Void] = []
    private var postUnlockedHandlers: [([String: Any]) -> Void] = []
    private var joinedPostHandlers: [([String: Any]) -> Void] = []
    private var removedFromGroupHandlers: [(Int) -> Void] = []
    private var addedToGroupHandlers: [(Int, [[String: Any]]) -> Void] = []
    private var friendRequestAcceptedHandlers: [([String: Any]) -> Void] = []
    private var friendRemovedHandlers: [(Int) -> Void] = []
    private var newPullUpPhotoHandlers: [([String: Any]) -> Void] = []
    private var newReactionHandlers: [([String: Any]) -> Void] = []
    private var reactionRemovedHandlers: [([String: Any]) -> Void] = []
    private var newReactionPhotoHandlers: [([String: Any]) -> Void] = []
    private var reactionRemovedPhotoHandlers: [([String: Any]) -> Void] = []
    private var userUpdatedHandlers: [([String: Any]) -> Void] = []
    private var friendRequestSentHandlers: [([String: Any]) -> Void] = []
    private var friendRequestDeclinedHandlers: [(Int) -> Void] = []
    private var accountDeletedHandlers: [(Int) -> Void] = []
    private var attendeeDoneHandlers: [(Int, Int) -> Void] = []
    private var accountDeletedSelfHandlers: [() -> Void] = []
    private var friendRequestCancelledHandlers: [(Int) -> Void] = []
    private var newFriendRequestHandlers: [() -> Void] = []
    private var manager: SocketManager
    private var socket: SocketIOClient
    
    private init() {
        #if DEBUG
        let socketURL = URL(string: "https://pullup-backend-development.up.railway.app")!
        #else
        let socketURL = URL(string: "https://api.hellopullup.app")!
        #endif
        manager = SocketManager(
            socketURL: socketURL,
            config: [.log(false), .compress]
        )
        socket = manager.defaultSocket
    }
    
    // MARK: - Functions
    
    func connect(userId: Int, onConnected: (() -> Void)? = nil) {
        socket.off(clientEvent: .connect)
        socket.off(clientEvent: .error)
        socket.on(clientEvent: .connect) { [weak self] _, _ in
            self?.socket.emit("join", userId)
            DispatchQueue.main.async {
                onConnected?()
            }
        }
        socket.on(clientEvent: .error) { data, _ in
        }
        if socket.status != .connected && socket.status != .connecting {
            socket.connect()
        } else if socket.status == .connected {
            socket.emit("join", userId)
            onConnected?()
        }
    }

    func disconnect() {
        socket.disconnect()
    }
    
    func onNewPost(handler: @escaping ([String: Any]) -> Void) {
        newPostHandlers.append(handler)
        if newPostHandlers.count == 1 {
            socket.on("new_post") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let postDict = dict["post"] as? [String: Any] else { return }
                DispatchQueue.main.async {
                    self.newPostHandlers.forEach { $0(postDict) }
                }
            }
        }
    }

    func onNewAttendee(handler: @escaping (Int, [String: Any]) -> Void) {
        newAttendeeHandlers.append(handler)
        if newAttendeeHandlers.count == 1 {
            socket.on("new_attendee") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let postId = dict["postId"] as? Int,
                      let userDict = dict["user"] as? [String: Any] else { return }
                DispatchQueue.main.async {
                    self.newAttendeeHandlers.forEach { $0(postId, userDict) }
                }
            }
        }
    }

    func onAttendeeLeft(handler: @escaping (Int, Int) -> Void) {
        attendeeLeftHandlers.append(handler)
        if attendeeLeftHandlers.count == 1 {
            socket.on("attendee_left") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let postId = dict["postId"] as? Int,
                      let userId = dict["userId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.attendeeLeftHandlers.forEach { $0(postId, userId) }
                }
            }
        }
    }
    
    func onNewFriendRequest(handler: @escaping () -> Void) {
        newFriendRequestHandlers.append(handler)
        if newFriendRequestHandlers.count == 1 {
            socket.on("new_friend_request") { [weak self] _, _ in
                guard let self else { return }
                DispatchQueue.main.async {
                    self.newFriendRequestHandlers.forEach { $0() }
                }
            }
        }
    }
    
    func removeHandler(for event: String) {
        socket.off(event)
    }
    
    func onPostDeleted(handler: @escaping (Int) -> Void) {
        postDeletedHandlers.append(handler)
        if postDeletedHandlers.count == 1 {
            socket.on("post_deleted") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let postId = dict["postId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.postDeletedHandlers.forEach { $0(postId) }
                }
            }
        }
    }

    func onPostLocked(handler: @escaping (Int) -> Void) {
        postLockedHandlers.append(handler)
        if postLockedHandlers.count == 1 {
            socket.on("post_locked") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let postId = dict["postId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.postLockedHandlers.forEach { $0(postId) }
                }
            }
        }
    }

    func onPostUnlocked(handler: @escaping ([String: Any]) -> Void) {
        postUnlockedHandlers.append(handler)
        if postUnlockedHandlers.count == 1 {
            socket.on("post_unlocked") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let postDict = dict["post"] as? [String: Any] else { return }
                DispatchQueue.main.async {
                    self.postUnlockedHandlers.forEach { $0(postDict) }
                }
            }
        }
    }
    
    func onJoinedPost(handler: @escaping ([String: Any]) -> Void) {
        joinedPostHandlers.append(handler)
        if joinedPostHandlers.count == 1 {
            socket.on("joined_post") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let postDict = dict["post"] as? [String: Any] else { return }
                DispatchQueue.main.async {
                    self.joinedPostHandlers.forEach { $0(postDict) }
                }
            }
        }
    }
    
    func onRemovedFromGroup(handler: @escaping (Int) -> Void) {
        removedFromGroupHandlers.append(handler)
        if removedFromGroupHandlers.count == 1 {
            socket.on("removed_from_group") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let groupId = dict["groupId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.removedFromGroupHandlers.forEach { $0(groupId) }
                }
            }
        }
    }

    func onAddedToGroup(handler: @escaping (Int, [[String: Any]]) -> Void) {
        addedToGroupHandlers.append(handler)
        if addedToGroupHandlers.count == 1 {
            socket.on("added_to_group") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let groupId = dict["groupId"] as? Int,
                      let posts = dict["posts"] as? [[String: Any]] else {
                    return
                }
                DispatchQueue.main.async {
                    self.addedToGroupHandlers.forEach { $0(groupId, posts) }
                }
            }
        }
    }
    
    func onFriendRequestAccepted(handler: @escaping ([String: Any]) -> Void) {
        friendRequestAcceptedHandlers.append(handler)
        if friendRequestAcceptedHandlers.count == 1 {
            socket.on("friend_request_accepted") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let friendDict = dict["friend"] as? [String: Any] else {
                    return
                }
                DispatchQueue.main.async {
                    self.friendRequestAcceptedHandlers.forEach { $0(friendDict) }
                }
            }
        }
    }
    
    func onFriendRemoved(handler: @escaping (Int) -> Void) {
        friendRemovedHandlers.append(handler)
        if friendRemovedHandlers.count == 1 {
            socket.on("friend_removed") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let userId = dict["userId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.friendRemovedHandlers.forEach { $0(userId) }
                }
            }
        }
    }
    
    func onNewPullUpPhoto(handler: @escaping ([String: Any]) -> Void) {
        newPullUpPhotoHandlers.append(handler)
        if newPullUpPhotoHandlers.count == 1 {
            socket.on("new_pull_up_photo") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let photoDict = dict["photo"] as? [String: Any] else { return }
                DispatchQueue.main.async {
                    self.newPullUpPhotoHandlers.forEach { $0(photoDict) }
                }
            }
        }
    }
    
    func onNewReaction(handler: @escaping ([String: Any]) -> Void) {
        newReactionHandlers.append(handler)
        if newReactionHandlers.count == 1 {
            socket.on("new_reaction") { [weak self] data, _ in
                guard let self, let dict = data[0] as? [String: Any] else { return }
                DispatchQueue.main.async { self.newReactionHandlers.forEach { $0(dict) } }
            }
        }
    }

    func onReactionRemoved(handler: @escaping ([String: Any]) -> Void) {
        reactionRemovedHandlers.append(handler)
        if reactionRemovedHandlers.count == 1 {
            socket.on("reaction_removed") { [weak self] data, _ in
                guard let self, let dict = data[0] as? [String: Any] else { return }
                DispatchQueue.main.async { self.reactionRemovedHandlers.forEach { $0(dict) } }
            }
        }
    }

    func onNewReactionPhoto(handler: @escaping ([String: Any]) -> Void) {
        newReactionPhotoHandlers.append(handler)
        if newReactionPhotoHandlers.count == 1 {
            socket.on("new_reaction_photo") { [weak self] data, _ in
                guard let self, let dict = data[0] as? [String: Any] else { return }
                DispatchQueue.main.async { self.newReactionPhotoHandlers.forEach { $0(dict) } }
            }
        }
    }

    func onReactionRemovedPhoto(handler: @escaping ([String: Any]) -> Void) {
        reactionRemovedPhotoHandlers.append(handler)
        if reactionRemovedPhotoHandlers.count == 1 {
            socket.on("reaction_removed_photo") { [weak self] data, _ in
                guard let self, let dict = data[0] as? [String: Any] else { return }
                DispatchQueue.main.async { self.reactionRemovedPhotoHandlers.forEach { $0(dict) } }
            }
        }
    }
    
    func onUserUpdated(handler: @escaping ([String: Any]) -> Void) {
        userUpdatedHandlers.append(handler)
        if userUpdatedHandlers.count == 1 {
            socket.on("user_updated") { [weak self] data, _ in
                guard let self, let dict = data[0] as? [String: Any] else { return }
                DispatchQueue.main.async { self.userUpdatedHandlers.forEach { $0(dict) } }
            }
        }
    }
    
    func onFriendRequestCancelled(handler: @escaping (Int) -> Void) {
        friendRequestCancelledHandlers.append(handler)
        if friendRequestCancelledHandlers.count == 1 {
            socket.on("friend_request_cancelled") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let fromUserId = dict["fromUserId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.friendRequestCancelledHandlers.forEach { $0(fromUserId) }
                }
            }
        }
    }
    
    func onFriendRequestSent(handler: @escaping ([String: Any]) -> Void) {
        friendRequestSentHandlers.append(handler)
        if friendRequestSentHandlers.count == 1 {
            socket.on("friend_request_sent") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let receiverDict = dict["receiver"] as? [String: Any] else { return }
                DispatchQueue.main.async {
                    self.friendRequestSentHandlers.forEach { $0(receiverDict) }
                }
            }
        }
    }
    
    func onFriendRequestDeclined(handler: @escaping (Int) -> Void) {
        friendRequestDeclinedHandlers.append(handler)
        if friendRequestDeclinedHandlers.count == 1 {
            socket.on("friend_request_declined") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let userId = dict["userId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.friendRequestDeclinedHandlers.forEach { $0(userId) }
                }
            }
        }
    }
    
    func onAccountDeleted(handler: @escaping (Int) -> Void) {
        accountDeletedHandlers.append(handler)
        if accountDeletedHandlers.count == 1 {
            socket.on("account_deleted") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let userId = dict["userId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.accountDeletedHandlers.forEach { $0(userId) }
                }
            }
        }
    }
    
    func onAttendeeDone(handler: @escaping (Int, Int) -> Void) {
        attendeeDoneHandlers.append(handler)
        if attendeeDoneHandlers.count == 1 {
            socket.on("attendee_done") { [weak self] data, _ in
                guard let self,
                      let dict = data[0] as? [String: Any],
                      let postId = dict["postId"] as? Int,
                      let userId = dict["userId"] as? Int else { return }
                DispatchQueue.main.async {
                    self.attendeeDoneHandlers.forEach { $0(postId, userId) }
                }
            }
        }
    }
    
    func onAccountDeletedSelf(handler: @escaping () -> Void) {
        accountDeletedSelfHandlers.append(handler)
        if accountDeletedSelfHandlers.count == 1 {
            socket.on("account_deleted_self") { [weak self] _, _ in
                guard let self else { return }
                DispatchQueue.main.async {
                    self.accountDeletedSelfHandlers.forEach { $0() }
                }
            }
        }
    }
}
