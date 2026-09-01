//
//  ReactionsRowView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/10/26.
//

import SwiftUI

/// The main view for the reaction rows on posts
struct ReactionsRowView: View {
    
    // MARK: - Properties
    
    @State private var showReactionList = false
    private var totalCount: Int { reactions.count }
    private var hasCurrentUser: Bool { grouped.contains { $0.hasCurrentUser } }
    let reactions: [Reaction]
    let currentUserId: Int?
    var isPostAuthor: Bool = false

    // MARK: - UI

    var body: some View {
        if !grouped.isEmpty {
            Button {
                showReactionList = true
            } label: {
                HStack(spacing: 4) {
                    ForEach(grouped.prefix(3), id: \.emoji) { group in
                        Text(group.emoji)
                            .font(.system(size: 16))
                    }
                    Text("\(totalCount)")
                        .font(Constants.Fonts.labelBold)
                        .foregroundStyle(hasCurrentUser || isPostAuthor ? Constants.Colors.coral : Color.gray)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Constants.Colors.white.opacity(0.7))
                        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                )
                .overlay(
                    Capsule()
                        .stroke(hasCurrentUser || isPostAuthor ? Constants.Colors.coral.opacity(0.4) : Color.gray.opacity(0.2), lineWidth: 1)
                )
                .contentShape(Capsule())
            }
            .sheet(isPresented: $showReactionList) {
                ReactionListView(reactions: reactions)
            }
        }
    }
    
    // MARK: - Supporting
    
    private var grouped: [(emoji: String, count: Int, hasCurrentUser: Bool)] {
        var dict: [String: (count: Int, hasCurrentUser: Bool)] = [:]
        for reaction in reactions {
            let has = reaction.user?.id == currentUserId
            if let existing = dict[reaction.emoji] {
                dict[reaction.emoji] = (existing.count + 1, existing.hasCurrentUser || has)
            } else {
                dict[reaction.emoji] = (1, has)
            }
        }
        return dict.map { (emoji: $0.key, count: $0.value.count, hasCurrentUser: $0.value.hasCurrentUser) }
            .sorted { $0.count > $1.count }
    }
}
