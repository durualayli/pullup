//
//  CreateGroupViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/5/26.
//

import Foundation
import Combine

/// The view model for CreateGroupView
@MainActor
class CreateGroupViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var friends: [User] = []
    @Published var selectedIds: Set<Int> = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    // MARK: - Fetch
    
    func fetchFriends() async {
        do {
            friends = try await NetworkManager.shared.fetchFriends()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    // MARK: - Activities

    func createGroup(name: String, imageUrl: String?) async -> GroupModel? {
        guard !name.isEmpty else {
            errorMessage = "please enter a group name"
            return nil
        }
        isLoading = true
        do {
            let group = try await NetworkManager.shared.createGroup(
                name: name,
                memberIds: Array(selectedIds),
                imageUrl: imageUrl
            )
            isLoading = false
            return group
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
            return nil
        }
    }
}
