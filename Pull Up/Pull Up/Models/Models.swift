//
//  Models.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/4/26.
//

import Foundation

// MARK: - Auth

struct AuthResponse: Codable {
    let token: String
    let user: User
}

struct User: Codable, Identifiable, Equatable {
    let id: Int
    let email: String
    let username: String?
    let name: String
    var profileImageUrl: String?
}

// MARK: - Posts

struct Attendee: Codable, Identifiable, Equatable {
    let id: Int
    let user: User
    var isDone: Bool
    let createdAt: String
}

struct Post: Codable, Identifiable, Equatable {
    let id: Int
    let title: String
    let time: String
    let going: Int
    let author: User
    var attendees: [Attendee]
    var reactions: [Reaction]
    let group: GroupModel?
    let imageUrl: String?
    let isLocked: Bool
    let createdAt: String
}

struct Reaction: Codable, Identifiable, Equatable {
    let id: Int
    let emoji: String
    let user: User?
    let createdAt: String
}

struct PullUpPhoto: Codable, Identifiable, Equatable {
    let id: Int
    let frontImageUrl: String
    let backImageUrl: String
    let author: User
    let post: Post?
    let reactions: [Reaction]
    let createdAt: String
}

// MARK: - Friends

struct FriendRequest: Codable, Identifiable {
    let id: Int
    let requester: User?
    let receiver: User?
    let status: String
    let createdAt: String
}

struct GroupModel: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let creator: User
    let members: [GroupMember]
    let imageUrl: String?
    let createdAt: String
}

struct GroupMember: Codable, Identifiable, Equatable {
    let id: Int
    let user: User
}

struct SuggestedUser: Codable, Identifiable {
    let user: User
    let mutualCount: Int
    var id: Int { user.id }
}

// MARK: - Supporting

struct SelectedPhotoId: Identifiable {
    let id: Int
}

struct ReportTarget: Identifiable {
    let id: Int
    let type: String
}

struct PhotosResponse: Codable {
    let photos: [PullUpPhoto]
    let isFriend: Bool
}

struct StreakResponse: Codable {
    let streak: Int
    let isFriend: Bool
}

struct IdentifiableString: Identifiable {
    let value: String
    var id: String { value }
}
