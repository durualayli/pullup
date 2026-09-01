//
//  ShareCardView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/24/26.
//

import SwiftUI

/// The shareable card view for a pull-up photo
struct ShareCardView: View {
    
    // MARK: - Properties
    
    let backImage: UIImage
    let frontImage: UIImage
    let photo: PullUpPhoto
    private let cardWidth: CGFloat = 400
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral
                .ignoresSafeArea()
            VStack(spacing: 0) {
                backImageSection
                frontImageSection
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 24)
        }
        .frame(width: cardWidth)
    }
    
    // MARK: - Supporting
    
    private var backImageSection: some View {
        ZStack(alignment: .topLeading) {
            Image(uiImage: backImage)
                .resizable()
                .scaledToFill()
                .frame(width: cardWidth - 42, height: 260)
                .clipped()
            backImageOverlay
        }
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: 24,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 24
        ))
        .customShadow()
    }
    
    private var backImageOverlay: some View {
        VStack(alignment: .leading) {
            Text(photo.author.name)
                .font(Constants.Fonts.bodyBold)
                .foregroundStyle(.white)
            Text("pulled up to \(photo.post?.title ?? "")")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(.white)
        }
        .padding(16)
        .customShadow()
    }
    
    private var frontImageSection: some View {
        ZStack(alignment: .bottomLeading) {
            Image(uiImage: frontImage)
                .resizable()
                .scaledToFill()
                .frame(width: cardWidth - 42, height: 260)
                .clipped()
            frontImageOverlay
        }
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: 24,
            bottomTrailingRadius: 24,
            topTrailingRadius: 0
        ))
        .customShadow()
    }
    
    private var frontImageOverlay: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("@\(photo.author.username ?? "") · \(formattedDate)")
                .font(Constants.Fonts.bodyBold)
            Text("Pull Up? Plan, Show Up, Repeat")
                .font(Constants.Fonts.labelNormal)
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(16)
        .customShadow()
    }
    
    private var formattedDate: String {
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = isoFormatter.date(from: photo.createdAt) else { return "" }
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MMM d, yyyy"
        return dateFormatter.string(from: date)
    }
}
