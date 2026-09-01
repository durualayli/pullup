//
//  ChangePasswordViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/28/26.
//

import Foundation
import Combine

/// The view model for ChangePasswordView
@MainActor
class ChangePasswordViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var success = false
    
    // MARK: - Change
    
    func changePassword(current: String, new: String, confirm: String) async {
        guard new == confirm else {
            errorMessage = "passwords don't match"
            return
        }
        isLoading = true
        errorMessage = nil
        do {
            try await NetworkManager.shared.changePassword(
                currentPassword: current,
                newPassword: new
            )
            success = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
