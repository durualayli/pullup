//
//  BlockedUsersView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/3/26.
//

import SwiftUI

/// The main view for viewing all the blocked users
struct BlockedUsersView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = BlockedUsersViewModel()
    
    // MARK: - UI

    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                title
                content
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationBarBackButtonHidden(true)
        .task {
            await viewModel.fetchBlockedUsers()
        }
    }
    
    // MARK: - Supporting
    
    private var title: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(Constants.Colors.titleColor)
                    .font(.system(size: 18, weight: .semibold))
            }
            Text("blocked users")
                .font(Constants.Fonts.s2)
                .foregroundStyle(Constants.Colors.titleColor)
        }
    }
    
    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            loadingView
        } else if viewModel.blockedUsers.isEmpty {
            emptyView
        } else {
            blockedList
        }
    }
    
    private var loadingView: some View {
        ProgressView().tint(Constants.Colors.white)
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
    }
    
    private var emptyView: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("no blocked users")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .multilineTextAlignment(.center)
            Text("when you block someone, they appear here")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
    
    private var blockedList: some View {
        ForEach(viewModel.blockedUsers) { user in
            blockedRow(user: user)
        }
    }
    
    private func blockedRow(user: User) -> some View {
        HStack {
            ProfileImageView(user: user, size: 32)
            VStack (alignment: .leading) {
                Text(user.name)
                    .font(Constants.Fonts.bodyBold)
                    .foregroundStyle(Constants.Colors.white)
                    .lineLimit(1)
                Text("@\(user.username ?? "")")
                    .font(Constants.Fonts.labelLight)
                    .foregroundStyle(Constants.Colors.grayPale)
                    .lineLimit(1)
            }
            Spacer()
            unblockButton(user: user)
        }
    }
    
    private func unblockButton(user: User) -> some View {
        Button {
            Task { await viewModel.unblockUser(userId: user.id) }
        } label: {
            Text("unblock")
                .font(Constants.Fonts.labelBold)
                .foregroundStyle(Constants.Colors.coral)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Constants.Colors.titleColor)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}
