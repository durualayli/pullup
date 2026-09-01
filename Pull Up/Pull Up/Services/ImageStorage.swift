//
//  ImageStorage.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/17/26.
//

import Combine
import Foundation
import SwiftUI

/// The image storage manager
struct ImageStorage {
    
    static func saveImages(back: UIImage, front: UIImage, postId: Int) {
        if let backData = back.jpegData(compressionQuality: 0.6) {
            UserDefaults.standard.set(backData, forKey: "backImage_\(postId)")
        }
        if let frontData = front.jpegData(compressionQuality: 0.6) {
            UserDefaults.standard.set(frontData, forKey: "frontImage_\(postId)")
        }
    }

    static func loadImages(postId: Int) -> (back: UIImage, front: UIImage)? {
        guard let backData = UserDefaults.standard.data(forKey: "backImage_\(postId)"),
              let frontData = UserDefaults.standard.data(forKey: "frontImage_\(postId)"),
              let back = UIImage(data: backData),
              let front = UIImage(data: frontData) else { return nil }
        return (back, front)
    }

    static func clearImages(postId: Int) {
        UserDefaults.standard.removeObject(forKey: "backImage_\(postId)")
        UserDefaults.standard.removeObject(forKey: "frontImage_\(postId)")
    }
}
