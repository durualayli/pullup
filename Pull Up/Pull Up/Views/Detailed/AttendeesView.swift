//
//  AttendeesView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/6/26.
//

import SwiftUI

/// The main view for viewing all the attendees
struct AttendeesView: View {
    
    // MARK: - Properties
    
    @EnvironmentObject private var badgeManager: BadgeManager
    @State private var lastSeenDate: Date = Date()
    let post: Post
    
    // MARK: - UI

    var body: some View {
        NavigationStack {
            ZStack {
                Constants.Colors.coral.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 20) {
                    header
                    attendeesList
                }
                .padding(.horizontal, 24)
            }
        }
        .onAppear {
            let dict = UserDefaults.standard.dictionary(forKey: "lastSeenAttendees") as? [String: Double] ?? [:]
            lastSeenDate = Date(timeIntervalSince1970: dict["\(post.id)"] ?? 0)
            badgeManager.markAttendeesSeen(postId: post.id)
        }
    }
    
    // MARK: - Supporting
    
    private var header: some View {
        Text("who's going")
            .font(Constants.Fonts.s2)
            .foregroundStyle(Constants.Colors.titleColor)
            .padding(.top, 24)
    }

    private var attendeesList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                ForEach(post.attendees) { attendee in
                    HStack {
                        ProfileImageView(user: attendee.user, size: 36, tappable: true)
                        VStack(alignment: .leading) {
                            Text(attendee.user.name)
                                .font(Constants.Fonts.bodyBold)
                                .foregroundStyle(Constants.Colors.white)
                                .lineLimit(1)
                            Text("@\(attendee.user.username ?? "")")
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                        Spacer()
                        if badgeManager.isNewAttendee(attendee, postId: post.id, lastSeenDate: lastSeenDate) {
                            Text("new")
                                .font(Constants.Fonts.labelBold)
                                .foregroundStyle(Constants.Colors.coral)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Constants.Colors.white.opacity(0.8))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
    }
}
