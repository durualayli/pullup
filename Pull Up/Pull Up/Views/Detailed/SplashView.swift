//
//  SplashView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/12/26.
//

import SwiftUI

/// The main view for the splash view with animation
struct SplashView<Content: View>: View {
    
    // MARK: - Properties
    
    @ViewBuilder let content: () -> Content
    @State private var expanded = false
    @State private var finished = false
    @State private var appeared = false

    // MARK: - UI
    
    var body: some View {
        if finished {
            content()
        } else {
            ZStack {
                Constants.Colors.coral.ignoresSafeArea()
                HStack(spacing: 0) {
                    Text("p")
                    Text("ull ")
                        .opacity(expanded ? 1 : 0)
                        .animation(.easeInOut(duration: 0.4), value: expanded)
                    Text("u")
                    Text("p")
                        .opacity(expanded ? 1 : 0)
                        .animation(.easeInOut(duration: 0.4).delay(0.05), value: expanded)
                    Text("?")
                }
                .font(Constants.Fonts.s0)
                .foregroundStyle(Constants.Colors.titleColor)
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.9)
                .animation(.spring(response: 0.5, dampingFraction: 0.75), value: appeared)
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    appeared = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    expanded = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    withAnimation(.easeInOut(duration: 0.5)) {
                        finished = true
                    }
                }
            }
        }
    }
}
