//
//  FullScreenImageView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 8/5/26.
//

import SwiftUI
import Kingfisher

/// The main view for a full-screen image viewer
struct FullScreenImageView: View {
    let imageUrl: String
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            if let url = URL(string: imageUrl) {
                KFImage(url)
                    .placeholder {
                        ProgressView().tint(Constants.Colors.white)
                    }
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            
            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 28))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(Constants.Colors.white)
                    }
                    .padding(20)
                }
                Spacer()
            }
        }
        .onTapGesture {
            dismiss()
        }
    }
}
