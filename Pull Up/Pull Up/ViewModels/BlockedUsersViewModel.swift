//
//  BlockedUsersViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/3/26.
//

import Foundation
import Combine

/// The view model for BlockedUsersView
@MainActor
class BlockedUsersViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var blockedUsers: [User] = []
    @Published var isLoading = true
    @Published var errorMessage: String?
    
    // MARK: - Fetch
    
    func fetchBlockedUsers() async {
        isLoading = true
        do {
            blockedUsers = try await NetworkManager.shared.fetchBlockedUsers()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    // MARK: - Unblock
    
    func unblockUser(userId: Int) async {
        blockedUsers.removeAll { $0.id == userId }
        do {
            try await NetworkManager.shared.unblockUser(userId: userId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchBlockedUsers()
        }
    }
}
