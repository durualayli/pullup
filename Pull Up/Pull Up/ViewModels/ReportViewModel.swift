//
//  ReportViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/3/26.
//

import Combine
import Foundation

/// The view model for ReportView
@MainActor
class ReportViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var reason = "harassment"
    @Published var details = ""
    @Published var isSubmitting = false
    @Published var errorMessage: String?
    let reasons = ["harassment", "inappropriate content", "impersonation", "spam", "objectionable content", "other"]
    
    // MARK: - Submit
    
    func submit(targetType: String, targetId: Int) async -> Bool {
        isSubmitting = true
        do {
            try await NetworkManager.shared.reportContent(
                targetType: targetType,
                targetId: targetId,
                reason: reason,
                details: details.isEmpty ? nil : details
            )
            isSubmitting = false
            return true
        } catch {
            errorMessage = error.localizedDescription
            isSubmitting = false
            return false
        }
    }
}
