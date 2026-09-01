//
//  OnboardingView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/11/26.
//

import SwiftUI

/// The main view for the onboarding screen
struct OnboardingView: View {
    
    // MARK: - Properties
    
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @EnvironmentObject private var viewModel: LoginViewModel
    @Binding var startWithSignup: Bool
    @State private var currentPage = 0
    @State private var showLogin = false
    @State private var showSignup = false

    let pages: [OnboardingPage] = [
        OnboardingPage(imageName: "onboarding1"),
        OnboardingPage(imageName: "onboarding2"),
        OnboardingPage(imageName: "onboarding3"),
        OnboardingPage(imageName: "onboarding4")
    ]
    
    // MARK: - UI

    var body: some View {
        ZStack {
            imageCarousel
            VStack {
                skipButton
                Spacer()
                pageIndicator
                buttons
            }
        }
        .preferredColorScheme(.light)
        .fullScreenCover(isPresented: $showSignup) {
            LoginView(startWithSignup: true)
                .environmentObject(viewModel)
        }
        .fullScreenCover(isPresented: $showLogin) {
            LoginView(startWithSignup: false)
                .environmentObject(viewModel)
        }
    }
    
    // MARK: - Supporting
    
    private var imageCarousel: some View {
        TabView(selection: $currentPage) {
            ForEach(0..<pages.count, id: \.self) { index in
                GeometryReader { geo in
                    Image(pages[index].imageName)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.bottom)
                        .clipped()
                }
                .ignoresSafeArea()
                .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .ignoresSafeArea()
    }
    
    private var skipButton: some View {
        HStack {
            Spacer()
            if currentPage < pages.count - 1 {
                Button {
                    withAnimation(.easeInOut) {
                        currentPage = pages.count - 1
                    }
                } label: {
                    Text("skip")
                        .font(Constants.Fonts.labelNormal)
                        .foregroundStyle(Constants.Colors.white.opacity(0.8))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Constants.Colors.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .contentShape(RoundedRectangle(cornerRadius: 20))
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 60)
    }
    
    private var pageIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<pages.count, id: \.self) { index in
                Capsule()
                    .fill(index == currentPage ? Constants.Colors.white : Constants.Colors.white.opacity(0.3))
                    .frame(width: index == currentPage ? 28 : 8, height: 8)
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: currentPage)
            }
        }
        .padding(.bottom, 5)
    }
    
    private var buttons: some View {
        VStack(spacing: 8) {
            if currentPage == pages.count - 1 {
                Button {
                    startWithSignup = true
                    hasSeenOnboarding = true
                } label: {
                    HStack {
                        Text("let's pull up")
                            .font(Constants.Fonts.labelBold)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Constants.Colors.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                    .customShadow()
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                Button {
                    startWithSignup = false
                    hasSeenOnboarding = true
                } label: {
                    Text("already pulling up? log in")
                        .font(Constants.Fonts.labelNormal)
                        .foregroundStyle(Constants.Colors.white.opacity(0.8))
                }
                .transition(.opacity)
            } else {
                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        currentPage += 1
                    }
                } label: {
                    HStack {
                        Text("next")
                            .font(Constants.Fonts.labelBold)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Constants.Colors.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                    .customShadow()
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 10)
        .animation(.easeInOut(duration: 0.3), value: currentPage)
    }
}

struct OnboardingPage {
    let imageName: String
}

// MARK: - Previews

#Preview {
    OnboardingView(startWithSignup: .constant(false))
        .environmentObject(LoginViewModel())
}
