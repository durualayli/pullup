//
//  ReactionPickerView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/10/26.
//

import SwiftUI

struct ReactionPickerView: View {

    // MARK: - Properties

    let onSelect: (String) -> Void
    let currentUserReaction: String? 
    let onDismiss: () -> Void
    let emojis = [
        "🔥", "❤️", "👀", "🙌",
        "😂", "😍", "🎉", "💪", "😮", "👏", "🥳", "❤️‍🔥",
        "🫶", "💯", "😭", "🤩", "🙏", "✨", "😎", "🤣",
        "😅", "🫡", "💀", "🤯", "😤", "🥹", "😇", "🤝"
    ]

    // MARK: - UI

    var body: some View {
        ZStack {
            Constants.Colors.coral
                .ignoresSafeArea()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 12) {
                ForEach(emojis, id: \.self) { emoji in
                    Button {
                        onSelect(emoji)
                    } label: {
                        Text(emoji)
                            .font(.system(size: 28))
                            .padding(6)
                            .glass()
                            .customShadow()
                            .clipShape(Circle())
                            .contentShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
            .drawingGroup()
        }
    }
}


