//
//  CardRenderer.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/24/26.
//

import SwiftUI
import Kingfisher

@MainActor
func renderShareImage(photo: PullUpPhoto, timeAgo: String) async -> UIImage? {
    guard let backImage = await downloadImage(from: photo.backImageUrl),
          let frontImage = await downloadImage(from: photo.frontImageUrl) else { return nil }
    
    let renderer = ImageRenderer(content: ShareCardView(
        backImage: backImage,
        frontImage: frontImage,
        photo: photo
    ))
    renderer.scale = 3.0
    return renderer.uiImage
}

func downloadImage(from urlString: String) async -> UIImage? {
    guard let url = URL(string: urlString) else { return nil }
    return await withCheckedContinuation { continuation in
        KingfisherManager.shared.retrieveImage(with: url) { result in
            switch result {
            case .success(let value):
                continuation.resume(returning: value.image)
            case .failure:
                continuation.resume(returning: nil)
            }
        }
    }
}
