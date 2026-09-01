//
//  HomeViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/4/26.
//

import Foundation
import Combine

/// The view model for HomeView
@MainActor
class HomeViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var posts: [Post] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    init() {
        setupSocketListeners()
    }
    
    // MARK: - Socket

    private func setupSocketListeners() {
        SocketService.shared.onNewPost { [weak self] postDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: postDict)
                let newPost = try JSONDecoder().decode(Post.self, from: data)
                if !self.posts.contains(where: { $0.id == newPost.id }) {
                    self.posts.insert(newPost, at: 0)
                }
            } catch {
                Task { await self.fetchPosts(showLoading: false) }
            }
        }

        SocketService.shared.onNewAttendee { [weak self] postId, userDict in
            guard let self else { return }
            guard let index = self.posts.firstIndex(where: { $0.id == postId }) else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: userDict)
                let user = try JSONDecoder().decode(User.self, from: data)
                let currentUserId = NetworkManager.shared.currentUser?.id
                if user.id == currentUserId { return }
                guard !self.posts[index].attendees.contains(where: { $0.user.id == user.id }) else { return }
                let newAttendee = Attendee(
                    id: Int(Date().timeIntervalSince1970),
                    user: user,
                    isDone: false,
                    createdAt: ISO8601DateFormatter().string(from: Date())
                )
                var updatedPost = self.posts[index]
                updatedPost = Post(
                    id: updatedPost.id,
                    title: updatedPost.title,
                    time: updatedPost.time,
                    going: updatedPost.going + 1,
                    author: updatedPost.author,
                    attendees: updatedPost.attendees + [newAttendee],
                    reactions: updatedPost.reactions,
                    group: updatedPost.group,
                    imageUrl: updatedPost.imageUrl,
                    isLocked: updatedPost.isLocked,
                    createdAt: updatedPost.createdAt
                )
                self.posts[index] = updatedPost
            } catch {
                Task { await self.fetchPosts(showLoading: false) }
            }
        }

        SocketService.shared.onAttendeeLeft { [weak self] postId, userId in
            guard let self else { return }
            guard let index = self.posts.firstIndex(where: { $0.id == postId }) else { return }
            let wasAttendee = self.posts[index].attendees.contains { $0.user.id == userId }
            self.posts[index] = Post(
                id: self.posts[index].id,
                title: self.posts[index].title,
                time: self.posts[index].time,
                going: wasAttendee ? max(0, self.posts[index].going - 1) : self.posts[index].going,
                author: self.posts[index].author,
                attendees: self.posts[index].attendees.filter { $0.user.id != userId },
                reactions: self.posts[index].reactions,
                group: self.posts[index].group,
                imageUrl: self.posts[index].imageUrl,
                isLocked: self.posts[index].isLocked,
                createdAt: self.posts[index].createdAt
            )
        }
        
        SocketService.shared.onPostDeleted { [weak self] postId in
            self?.posts.removeAll { $0.id == postId }
        }

        SocketService.shared.onPostLocked { [weak self] postId in
            guard let self else { return }
            if let index = self.posts.firstIndex(where: { $0.id == postId }) {
                let p = self.posts[index]
                self.posts[index] = Post(id: p.id, title: p.title, time: p.time, going: p.going,
                                         author: p.author, attendees: p.attendees, reactions: p.reactions, group: p.group,
                                         imageUrl: p.imageUrl, isLocked: true, createdAt: p.createdAt)
            }
        }

        SocketService.shared.onPostUnlocked { [weak self] postDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: postDict)
                let post = try JSONDecoder().decode(Post.self, from: data)
                if let index = self.posts.firstIndex(where: { $0.id == post.id }) {
                    self.posts[index] = post
                } else {
                    self.posts.insert(post, at: 0)
                }
            } catch {
                Task { await self.fetchPosts(showLoading: false) }
            }
        }
        
        SocketService.shared.onRemovedFromGroup { [weak self] groupId in
            guard let self else { return }
            self.posts.removeAll { $0.group?.id == groupId }
        }
        
        SocketService.shared.onAddedToGroup { [weak self] _, postDicts in
            guard let self else { return }
            for postDict in postDicts {
                do {
                    let data = try JSONSerialization.data(withJSONObject: postDict)
                    let post = try JSONDecoder().decode(Post.self, from: data)
                    if !self.posts.contains(where: { $0.id == post.id }) {
                        self.posts.append(post)
                    }
                } catch {
                }
            }
            self.posts.sort { $0.createdAt > $1.createdAt }
        }
        
        SocketService.shared.onFriendRemoved { [weak self] userId in
            guard let self else { return }
            self.posts.removeAll { $0.author.id == userId }
        }
        
        SocketService.shared.onNewReaction { [weak self] dict in
            guard let self,
                  let postId = dict["postId"] as? Int,
                  let emoji = dict["emoji"] as? String,
                  let userDict = dict["user"] as? [String: Any],
                  let userData = try? JSONSerialization.data(withJSONObject: userDict),
                  let user = try? JSONDecoder().decode(User.self, from: userData),
                  let index = self.posts.firstIndex(where: { $0.id == postId }) else { return }
            if user.id == NetworkManager.shared.currentUser?.id { return }
            var updatedReactions = self.posts[index].reactions.filter { $0.user?.id != user.id }
            let newReaction = Reaction(
                id: Int(Date().timeIntervalSince1970),
                emoji: emoji,
                user: user,
                createdAt: ISO8601DateFormatter().string(from: Date())
            )
            updatedReactions.append(newReaction)
            self.posts[index] = Post(
                id: self.posts[index].id, title: self.posts[index].title,
                time: self.posts[index].time, going: self.posts[index].going,
                author: self.posts[index].author, attendees: self.posts[index].attendees,
                reactions: updatedReactions,
                group: self.posts[index].group, imageUrl: self.posts[index].imageUrl,
                isLocked: self.posts[index].isLocked, createdAt: self.posts[index].createdAt
            )
        }
        
        SocketService.shared.onReactionRemoved { [weak self] dict in
            guard let self,
                  let postId = dict["postId"] as? Int,
                  let userId = dict["userId"] as? Int else { return }
            let isAccountDeleted = dict["isAccountDeleted"] as? Bool ?? false
            if let index = self.posts.firstIndex(where: { $0.id == postId }) {
                if isAccountDeleted {
                    self.posts[index].reactions = self.posts[index].reactions.map { reaction in
                        if reaction.user?.id == userId {
                            return Reaction(id: reaction.id, emoji: reaction.emoji, user: nil, createdAt: reaction.createdAt)
                        }
                        return reaction
                    }
                } else {
                    self.posts[index].reactions.removeAll { $0.user?.id == userId }
                }
            }
        }
        
        SocketService.shared.onUserUpdated { [weak self] dict in
            guard let self,
                  let userId = dict["id"] as? Int,
                  let userData = try? JSONSerialization.data(withJSONObject: dict),
                  let updatedUser = try? JSONDecoder().decode(User.self, from: userData) else { return }
            self.posts = self.posts.map { post in
                let updatedAttendees = post.attendees.map { attendee in
                    attendee.user.id == userId ?
                        Attendee(id: attendee.id, user: updatedUser, isDone: attendee.isDone, createdAt: attendee.createdAt) :
                        attendee
                }
                return Post(
                    id: post.id, title: post.title, time: post.time, going: post.going,
                    author: post.author.id == userId ? updatedUser : post.author,
                    attendees: updatedAttendees, reactions: post.reactions,
                    group: post.group, imageUrl: post.imageUrl, isLocked: post.isLocked,
                    createdAt: post.createdAt
                )
            }
        }
        
        SocketService.shared.onNewPullUpPhoto { [weak self] photoDict in
            guard let self,
                  let postIdRaw = photoDict["post"] as? [String: Any],
                  let postId = postIdRaw["id"] as? Int,
                  let authorDict = photoDict["author"] as? [String: Any],
                  let authorId = authorDict["id"] as? Int,
                  authorId == NetworkManager.shared.currentUser?.id,
                  let index = self.posts.firstIndex(where: { $0.id == postId }) else { return }
            let currentUserId = NetworkManager.shared.currentUser?.id
            let updatedAttendees = self.posts[index].attendees.map { attendee in
                if attendee.user.id == currentUserId {
                    return Attendee(id: attendee.id, user: attendee.user, isDone: true, createdAt: attendee.createdAt)
                }
                return attendee
            }
            self.posts[index] = Post(
                id: self.posts[index].id, title: self.posts[index].title,
                time: self.posts[index].time, going: self.posts[index].going,
                author: self.posts[index].author, attendees: updatedAttendees,
                reactions: self.posts[index].reactions, group: self.posts[index].group,
                imageUrl: self.posts[index].imageUrl, isLocked: self.posts[index].isLocked,
                createdAt: self.posts[index].createdAt
            )
        }
        
        SocketService.shared.onAttendeeDone { [weak self] postId, userId in
            guard let self else { return }
            if let index = self.posts.firstIndex(where: { $0.id == postId }) {
                if let attendeeIndex = self.posts[index].attendees.firstIndex(where: { $0.user.id == userId }) {
                    self.posts[index].attendees[attendeeIndex].isDone = true
                }
            }
        }
        
        SocketService.shared.onFriendRequestAccepted { [weak self] _ in
            guard let self else { return }
            Task { await self.fetchPosts(showLoading: false) }
        }
    }
    
    // MARK: - Fetch
    
    func fetchPosts(showLoading: Bool = true) async {
        if showLoading && posts.isEmpty { isLoading = true }
        do {
            if NetworkManager.shared.currentUser == nil {
                NetworkManager.shared.currentUser = try await NetworkManager.shared.fetchMe()
            }
            posts = try await NetworkManager.shared.fetchPosts()
        } catch {
            errorMessage = error.localizedDescription
        }
        if showLoading { isLoading = false }
    }
    
    // MARK: - Post activities
    
    func joinPost(postId: Int) async {
        guard let currentUser = NetworkManager.shared.currentUser else { return }
        if let index = posts.firstIndex(where: { $0.id == postId }) {
            let newAttendee = Attendee(
                id: Int(Date().timeIntervalSince1970),
                user: currentUser,
                isDone: false,
                createdAt: ISO8601DateFormatter().string(from: Date())
            )
            posts[index] = Post(
                id: posts[index].id,
                title: posts[index].title,
                time: posts[index].time,
                going: posts[index].going + 1,
                author: posts[index].author,
                attendees: posts[index].attendees + [newAttendee],
                reactions: posts[index].reactions,
                group: posts[index].group,
                imageUrl: posts[index].imageUrl,
                isLocked: posts[index].isLocked,
                createdAt: posts[index].createdAt
            )
        }
        do {
            try await NetworkManager.shared.joinPost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPosts(showLoading: false)
        }
    }

    func leavePost(postId: Int) async {
        guard let currentUserId = NetworkManager.shared.currentUser?.id else { return }
        if let index = posts.firstIndex(where: { $0.id == postId }) {
            posts[index] = Post(
                id: posts[index].id,
                title: posts[index].title,
                time: posts[index].time,
                going: max(0, posts[index].going - 1),
                author: posts[index].author,
                attendees: posts[index].attendees.filter { $0.user.id != currentUserId },
                reactions: posts[index].reactions,
                group: posts[index].group,
                imageUrl: posts[index].imageUrl,
                isLocked: posts[index].isLocked,
                createdAt: posts[index].createdAt
            )
        }
        do {
            try await NetworkManager.shared.leavePost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPosts(showLoading: false)
        }
    }
    
    func lockPost(postId: Int) async {
        if let index = posts.firstIndex(where: { $0.id == postId }) {
            let p = posts[index]
            posts[index] = Post(id: p.id, title: p.title, time: p.time, going: p.going,
                author: p.author, attendees: p.attendees, reactions: p.reactions, group: p.group,
                imageUrl: p.imageUrl, isLocked: true, createdAt: p.createdAt)
        }
        do {
            try await NetworkManager.shared.lockPost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPosts(showLoading: false)
        }
    }

    func unlockPost(postId: Int) async {
        if let index = posts.firstIndex(where: { $0.id == postId }) {
            let p = posts[index]
            posts[index] = Post(id: p.id, title: p.title, time: p.time, going: p.going,
                                author: p.author, attendees: p.attendees, reactions: p.reactions, group: p.group,
                imageUrl: p.imageUrl, isLocked: false, createdAt: p.createdAt)
        }
        do {
            try await NetworkManager.shared.unlockPost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPosts(showLoading: false)
        }
    }
    
    func deletePost(postId: Int) async {
        posts.removeAll { $0.id == postId }
        do {
            try await NetworkManager.shared.deletePost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPosts(showLoading: false)
        }
    }
    
    func timeAgo(from dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: dateString) else { return "" }
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(seconds / 60)m ago" }
        if seconds < 86400 { return "\(seconds / 3600)h ago" }
        return "\(seconds / 86400)d ago"
    }
    
    // MARK: - Reaction activities
    
    func addReaction(postId: Int, emoji: String) async {
        guard let index = posts.firstIndex(where: { $0.id == postId }) else { return }
        let currentUserId = NetworkManager.shared.currentUser?.id
        var updatedReactions = posts[index].reactions.filter { $0.user?.id != currentUserId }
        if let currentUser = NetworkManager.shared.currentUser {
            let newReaction = Reaction(
                id: Int(Date().timeIntervalSince1970),
                emoji: emoji,
                user: currentUser,
                createdAt: ISO8601DateFormatter().string(from: Date())
            )
            updatedReactions.append(newReaction)
        }
        posts[index] = Post(
            id: posts[index].id, title: posts[index].title, time: posts[index].time,
            going: posts[index].going, author: posts[index].author,
            attendees: posts[index].attendees, reactions: updatedReactions,
            group: posts[index].group, imageUrl: posts[index].imageUrl,
            isLocked: posts[index].isLocked, createdAt: posts[index].createdAt
        )
        do {
            try await NetworkManager.shared.addReactionToPost(postId: postId, emoji: emoji)
        } catch {
            await fetchPosts(showLoading: false)
        }
    }

    func removeReaction(postId: Int) async {
        guard let index = posts.firstIndex(where: { $0.id == postId }) else { return }
        let currentUserId = NetworkManager.shared.currentUser?.id
        posts[index] = Post(
            id: posts[index].id, title: posts[index].title, time: posts[index].time,
            going: posts[index].going, author: posts[index].author,
            attendees: posts[index].attendees,
            reactions: posts[index].reactions.filter { $0.user?.id != currentUserId },
            group: posts[index].group, imageUrl: posts[index].imageUrl,
            isLocked: posts[index].isLocked, createdAt: posts[index].createdAt
        )
        do {
            try await NetworkManager.shared.removeReactionFromPost(postId: postId)
        } catch {
            await fetchPosts(showLoading: false)
        }
    }
}
