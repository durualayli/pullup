//
//  ReactionListView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/11/26.
//

import SwiftUI

/// The main view for viewing all the reactions as a list
struct ReactionListView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    let reactions: [Reaction]

    // MARK: - UI
    
    var body: some View {
        NavigationStack {
            ZStack {
                Constants.Colors.coral.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 0) {
                    header
                    reactionGroup
                    reactionsList
                }
            }
        }
        .presentationDetents([.medium])
        .presentationCornerRadius(20)
    }
    
    // MARK: - Supporting
    
    private var header: some View {
        HStack {
            Text("reactions")
                .font(Constants.Fonts.s2)
                .foregroundStyle(Constants.Colors.titleColor)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .foregroundStyle(Constants.Colors.white)
                    .font(.system(size: 18, weight: .semibold))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 20)
    }
    
    private var reactionGroup: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(grouped, id: \.emoji) { group in
                    HStack(spacing: 4) {
                        Text(group.emoji)
                            .font(.system(size: 16))
                        Text("\(group.users.count)")
                            .font(Constants.Fonts.labelBold)
                            .foregroundStyle(Constants.Colors.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Constants.Colors.white.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 16)
    }

    private var reactionsList: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(reactions) { reaction in
                    HStack {
                        ProfileImageView(user: reaction.user, size: 36, tappable: true)
                        VStack(alignment: .leading) {
                            Text(reaction.user?.name ?? "deleted user")
                                .font(Constants.Fonts.bodyBold)
                                .foregroundStyle(Constants.Colors.white)
                                .lineLimit(1)
                            Text(reaction.user != nil ? "@\(reaction.user!.username ?? "")" : "")
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(reaction.emoji)
                            .font(.system(size: 22))
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
            }
        }
    }
    
    private var grouped: [(emoji: String, users: [User?])] {
        var dict: [String: [User?]] = [:]
        for reaction in reactions {
            dict[reaction.emoji, default: []].append(reaction.user)
        }
        return dict.map { (emoji: $0.key, users: $0.value) }
            .sorted { $0.users.count > $1.users.count }
    }
}
