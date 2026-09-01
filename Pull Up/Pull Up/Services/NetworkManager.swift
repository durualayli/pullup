//
//  NetworkManager.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/4/26.
//

import Foundation
import Combine

/// The network manager for every action across the app
class NetworkManager: ObservableObject {
    
    // MARK: - Properties
    
    static let shared = NetworkManager()
    #if DEBUG
    private let baseURL = "https://pullup-backend-development.up.railway.app"
    #else
    private let baseURL = "https://api.hellopullup.app"
    #endif
    private let tokenKey = "jwt_token"
    @Published var currentUser: User?

    private init() {}

    // MARK: - Helpers

    private func makeRequest(endpoint: String, method: String = "GET", body: [String: Any]? = nil) -> URLRequest {
        let url = URL(string: "\(baseURL)\(endpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = KeychainManager.shared.get(forKey: tokenKey) {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        return request
    }

    private func handleResponse(_ response: URLResponse, data: Data) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        if !(200...299).contains(httpResponse.statusCode) {
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let message = json["message"] as? String {
                throw NSError(domain: "", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: message])
            }
            throw URLError(.badServerResponse)
        }
    }

    // MARK: - Auth

    func signup(email: String, username: String, name: String, password: String, profileImageUrl: String? = nil) async throws {
        var body: [String: Any] = [
            "email": email,
            "username": username,
            "name": name,
            "password": password
        ]
        if let profileImageUrl { body["profileImageUrl"] = profileImageUrl }
        let request = makeRequest(endpoint: "/auth/signup", method: "POST", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func login(email: String, password: String) async throws -> AuthResponse {
        let request = makeRequest(endpoint: "/auth/login", method: "POST", body: [
            "email": email,
            "password": password
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        let auth = try JSONDecoder().decode(AuthResponse.self, from: data)
        KeychainManager.shared.save(auth.token, forKey: tokenKey)
        currentUser = auth.user
        return auth
    }

    func logout() async {
        try? await clearDeviceToken()
        KeychainManager.shared.delete(forKey: tokenKey)
        currentUser = nil
    }

    func isLoggedIn() -> Bool {
        return KeychainManager.shared.get(forKey: tokenKey) != nil
    }
    
    func deleteAccount() async throws {
        let request = makeRequest(endpoint: "/users/me", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        currentUser = nil
    }
    
    func forgotPassword(email: String) async throws -> String {
        let request = makeRequest(endpoint: "/auth/forgot-password", method: "POST", body: ["email": email])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct Response: Codable { let token: String }
        return try JSONDecoder().decode(Response.self, from: data).token
    }

    func checkResetToken(token: String) async throws -> Bool {
        let request = makeRequest(endpoint: "/auth/check-reset/\(token)")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct Response: Codable { let verified: Bool }
        return try JSONDecoder().decode(Response.self, from: data).verified
    }

    func resetPassword(token: String, newPassword: String) async throws {
        let request = makeRequest(endpoint: "/auth/reset-password", method: "POST", body: [
            "token": token,
            "newPassword": newPassword
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func changePassword(currentPassword: String, newPassword: String) async throws {
        let request = makeRequest(endpoint: "/auth/change-password", method: "POST", body: [
            "currentPassword": currentPassword,
            "newPassword": newPassword
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    func googleSignIn(idToken: String) async throws -> Bool {
        let request = makeRequest(endpoint: "/auth/google", method: "POST", body: [
            "idToken": idToken
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct GoogleAuthResponse: Codable {
            let token: String
            let user: User
            let needsUsername: Bool
        }
        let auth = try JSONDecoder().decode(GoogleAuthResponse.self, from: data)
        KeychainManager.shared.save(auth.token, forKey: tokenKey)
        currentUser = auth.user
        return auth.needsUsername
    }
    
    func appleSignIn(identityToken: String, name: String?) async throws -> Bool {
        var body: [String: Any] = ["identityToken": identityToken]
        if let name { body["name"] = name }
        let request = makeRequest(endpoint: "/auth/apple", method: "POST", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct AppleAuthResponse: Codable {
            let token: String
            let user: User
            let needsUsername: Bool
        }
        let auth = try JSONDecoder().decode(AppleAuthResponse.self, from: data)
        KeychainManager.shared.save(auth.token, forKey: tokenKey)
        currentUser = auth.user
        return auth.needsUsername
    }
    
    func setUsername(username: String, name: String, profileImageUrl: String? = nil) async throws -> User {
        var body: [String: Any] = ["username": username, "name": name]
        if let profileImageUrl { body["profileImageUrl"] = profileImageUrl }
        let request = makeRequest(endpoint: "/auth/set-username", method: "POST", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        let user = try JSONDecoder().decode(User.self, from: data)
        currentUser = user
        return user
    }
    
    func fetchUserCount() async throws -> Int {
        let request = makeRequest(endpoint: "/users/count")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct CountResponse: Codable { let count: Int }
        return try JSONDecoder().decode(CountResponse.self, from: data).count
    }

    // MARK: - Posts

    func fetchPosts() async throws -> [Post] {
        let request = makeRequest(endpoint: "/posts")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([Post].self, from: data)
    }
    
    func fetchPost(postId: Int) async throws -> Post {
        let request = makeRequest(endpoint: "/posts/\(postId)")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode(Post.self, from: data)
    }

    func createPost(title: String, time: String, groupId: Int? = nil, imageUrl: String? = nil) async throws -> Post {
        var body: [String: Any] = ["title": title, "time": time]
        if let groupId = groupId { body["groupId"] = groupId }
        if let imageUrl = imageUrl { body["imageUrl"] = imageUrl }
        let request = makeRequest(endpoint: "/posts", method: "POST", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode(Post.self, from: data)
    }
    
    func lockPost(postId: Int) async throws {
        let request = makeRequest(endpoint: "/posts/\(postId)/lock", method: "POST")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    func unlockPost(postId: Int) async throws {
        let request = makeRequest(endpoint: "/posts/\(postId)/unlock", method: "POST")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func deletePost(postId: Int) async throws {
        let request = makeRequest(endpoint: "/posts/\(postId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    // MARK: - Attendance

    func joinPost(postId: Int) async throws {
        let request = makeRequest(endpoint: "/posts/\(postId)/join", method: "POST")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func leavePost(postId: Int) async throws {
        let request = makeRequest(endpoint: "/posts/\(postId)/leave", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    // MARK: - Friends

    func fetchFriends() async throws -> [User] {
        let request = makeRequest(endpoint: "/friends")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([User].self, from: data)
    }
    
    func fetchSuggestedUsers(excludeIds: Set<Int> = []) async throws -> [SuggestedUser] {
        var endpoint = "/friends/suggested"
        if !excludeIds.isEmpty {
            let idsParam = excludeIds.map(String.init).joined(separator: ",")
            endpoint += "?excludeIds=\(idsParam)"
        }
        let request = makeRequest(endpoint: endpoint)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([SuggestedUser].self, from: data)
    }

    func fetchSentRequests() async throws -> [FriendRequest] {
        let request = makeRequest(endpoint: "/friends/sent")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([FriendRequest].self, from: data)
    }
    
    func searchUsers(query: String) async throws -> [SuggestedUser] {
        let request = makeRequest(endpoint: "/users/search?q=\(query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([SuggestedUser].self, from: data)
    }

    func sendFriendRequest(userId: Int) async throws {
        let request = makeRequest(endpoint: "/friends/request/\(userId)", method: "POST")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func acceptFriendRequest(friendshipId: Int) async throws -> User {
        let request = makeRequest(endpoint: "/friends/accept/\(friendshipId)", method: "POST")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct AcceptResponse: Codable { let friend: User }
        let result = try JSONDecoder().decode(AcceptResponse.self, from: data)
        return result.friend
    }
    
    func declineFriendRequest(friendshipId: Int) async throws {
        let request = makeRequest(endpoint: "/friends/decline/\(friendshipId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func fetchPendingRequests() async throws -> [FriendRequest] {
        let request = makeRequest(endpoint: "/friends/pending")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([FriendRequest].self, from: data)
    }
    
    func removeFriend(userId: Int) async throws {
        let request = makeRequest(endpoint: "/friends/\(userId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    func cancelFriendRequest(userId: Int) async throws {
        let request = makeRequest(endpoint: "/friends/request/\(userId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    // MARK: - Plans
    
    func fetchPlans() async throws -> [Post] {
        let request = makeRequest(endpoint: "/posts/mine")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([Post].self, from: data)
    }
    
    func markPostDone(postId: Int) async throws {
        let request = makeRequest(endpoint: "/posts/\(postId)/done", method: "POST")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    // MARK: - Groups

    func fetchGroups() async throws -> [GroupModel] {
        let request = makeRequest(endpoint: "/groups")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([GroupModel].self, from: data)
    }

    func createGroup(name: String, memberIds: [Int], imageUrl: String? = nil) async throws -> GroupModel {
        var body: [String: Any] = ["name": name, "memberIds": memberIds]
        if let imageUrl { body["imageUrl"] = imageUrl }
        let request = makeRequest(endpoint: "/groups", method: "POST", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode(GroupModel.self, from: data)
    }

    func updateGroup(groupId: Int, name: String, imageUrl: String?) async throws -> GroupModel {
        var body: [String: Any] = ["name": name]
        if let imageUrl { body["imageUrl"] = imageUrl }
        let request = makeRequest(endpoint: "/groups/\(groupId)", method: "PUT", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode(GroupModel.self, from: data)
    }

    func addGroupMember(groupId: Int, userId: Int) async throws {
        let request = makeRequest(endpoint: "/groups/\(groupId)/members", method: "POST", body: [
            "userId": userId
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func removeGroupMember(groupId: Int, userId: Int) async throws {
        let request = makeRequest(endpoint: "/groups/\(groupId)/members/\(userId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func deleteGroup(groupId: Int) async throws {
        let request = makeRequest(endpoint: "/groups/\(groupId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    // MARK: - Images
    
    func uploadImage(_ imageData: Data, folder: String) async throws -> String {
        let url = URL(string: "\(baseURL)/upload?folder=\(folder)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        if let token = KeychainManager.shared.get(forKey: tokenKey) {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"image\"; filename=\"image.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(imageData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct UploadResponse: Codable { let url: String }
        let result = try JSONDecoder().decode(UploadResponse.self, from: data)
        return result.url
    }
    
    // MARK: - Profile
    
    func fetchMe() async throws -> User {
        let request = makeRequest(endpoint: "/users/me")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode(User.self, from: data)
    }

    func updateProfile(name: String? = nil, username: String? = nil, profileImageUrl: String? = nil, silent: Bool = false) async throws -> User {
        var body: [String: Any] = ["silent": silent]
        if let name { body["name"] = name }
        if let username { body["username"] = username }
        if let profileImageUrl { body["profileImageUrl"] = profileImageUrl }
        let request = makeRequest(endpoint: "/users/me", method: "PUT", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode(User.self, from: data)
    }
    
    func fetchUserPullUpPhotos(userId: Int) async throws -> (photos: [PullUpPhoto], isFriend: Bool) {
        let request = makeRequest(endpoint: "/pullupphotos/user/\(userId)")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        let decoded = try JSONDecoder().decode(PhotosResponse.self, from: data)
        return (decoded.photos, decoded.isFriend)
    }
    
    // MARK: - Push notifications
    
    func saveDeviceToken(_ token: String) async throws {
        let request = makeRequest(
            endpoint: "/users/device-token",
            method: "POST",
            body: ["deviceToken": token]
        )
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    func clearDeviceToken() async throws {
        let request = makeRequest(endpoint: "/users/device-token", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    // MARK: - Pull Up Photos

    func fetchPullUpPhotos() async throws -> [PullUpPhoto] {
        let request = makeRequest(endpoint: "/pullupphotos")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([PullUpPhoto].self, from: data)
    }

    func createPullUpPhoto(postId: Int, frontImageUrl: String, backImageUrl: String) async throws -> PullUpPhoto {
        let request = makeRequest(endpoint: "/pullupphotos", method: "POST", body: [
            "postId": postId,
            "frontImageUrl": frontImageUrl,
            "backImageUrl": backImageUrl
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode(PullUpPhoto.self, from: data)
    }
    
    // MARK: - Streaks

    func saveTimezone() async throws {
        let timezone = TimeZone.current.identifier
        let request = makeRequest(endpoint: "/users/timezone", method: "POST", body: [
            "timezone": timezone
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func fetchPersonalStreak() async throws -> Int {
        let request = makeRequest(endpoint: "/streaks/personal")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct StreakResponse: Codable { let streak: Int }
        return try JSONDecoder().decode(StreakResponse.self, from: data).streak
    }

    func fetchFriendStreak(friendId: Int) async throws -> Int {
        let request = makeRequest(endpoint: "/streaks/friend/\(friendId)")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        struct StreakResponse: Codable { let streak: Int }
        return try JSONDecoder().decode(StreakResponse.self, from: data).streak
    }
    
    func fetchFriendPersonalStreak(userId: Int) async throws -> (streak: Int, isFriend: Bool) {
        let request = makeRequest(endpoint: "/streaks/personal/\(userId)")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        let decoded = try JSONDecoder().decode(StreakResponse.self, from: data)
        return (decoded.streak, decoded.isFriend)
    }
    
    // MARK: - Reactions

    func addReactionToPost(postId: Int, emoji: String) async throws {
        let request = makeRequest(endpoint: "/reactions/post/\(postId)", method: "POST", body: ["emoji": emoji])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func removeReactionFromPost(postId: Int) async throws {
        let request = makeRequest(endpoint: "/reactions/post/\(postId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func addReactionToPhoto(photoId: Int, emoji: String) async throws {
        let request = makeRequest(endpoint: "/reactions/photo/\(photoId)", method: "POST", body: ["emoji": emoji])
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func removeReactionFromPhoto(photoId: Int) async throws {
        let request = makeRequest(endpoint: "/reactions/photo/\(photoId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }
    
    // MARK: - Block and Report
    
    func reportContent(targetType: String, targetId: Int, reason: String, details: String?) async throws {
        var body: [String: Any] = ["targetType": targetType, "targetId": targetId, "reason": reason]
        if let details { body["details"] = details }
        let request = makeRequest(endpoint: "/reports", method: "POST", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func blockUser(userId: Int) async throws {
        let request = makeRequest(endpoint: "/blocks/\(userId)", method: "POST")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func unblockUser(userId: Int) async throws {
        let request = makeRequest(endpoint: "/blocks/\(userId)", method: "DELETE")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
    }

    func fetchBlockedUsers() async throws -> [User] {
        let request = makeRequest(endpoint: "/blocks")
        let (data, response) = try await URLSession.shared.data(for: request)
        try handleResponse(response, data: data)
        return try JSONDecoder().decode([User].self, from: data)
    }
}
