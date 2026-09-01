//
//  Pull_UpApp.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/2/26.
//

import SwiftUI
import GoogleSignIn

/// The app entry point
@main
struct Pull_UpApp: App {
    
    // MARK: - Properties
    
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @AppStorage("appearanceMode") private var appearanceMode: String = "system"
    @StateObject private var loginViewModel = LoginViewModel()
    @StateObject private var badgeManager = BadgeManager()
    @StateObject private var networkMonitor = NetworkMonitor()
    @State private var onboardingStartWithSignup = false
    
    init() {
        URLCache.shared = URLCache(
            memoryCapacity: 50 * 1024 * 1024,
            diskCapacity: 200 * 1024 * 1024,
            diskPath: nil
        )
        configureSegmentedControlAppearance()
    }
    
    // MARK: - UI

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .top) {
                SplashView {
                    if loginViewModel.isLoggedIn {
                        if loginViewModel.needsUsernameSetup {
                            SetUsernameView()
                                .environmentObject(loginViewModel)
                        } else {
                            NavigationStack {
                                MainView()
                                    .environmentObject(loginViewModel)
                                    .environmentObject(badgeManager)
                            }
                            .onAppear {
                                requestPushPermission()
                                Task { try? await NetworkManager.shared.saveTimezone() }
                            }
                            .onChange(of: loginViewModel.isLoggedIn) { _, isLoggedIn in
                                if isLoggedIn, let userId = NetworkManager.shared.currentUser?.id {
                                    Task { try? await NetworkManager.shared.saveTimezone() }
                                    SocketService.shared.connect(userId: userId)
                                    requestPushPermission()
                                } else {
                                    SocketService.shared.disconnect()
                                }
                            }
                        }
                    } else if !hasSeenOnboarding {
                        OnboardingView(startWithSignup: $onboardingStartWithSignup)
                            .environmentObject(loginViewModel)
                    } else {
                        NavigationStack {
                            LoginView(startWithSignup: onboardingStartWithSignup)
                                .environmentObject(loginViewModel)
                        }
                    }
                }
                .environmentObject(loginViewModel)
                .environmentObject(badgeManager)
                VStack {
                    HStack(spacing: 8) {
                        Image(systemName: "wifi.slash")
                            .font(.system(size: 14, weight: .semibold))
                        Text("no internet connection")
                            .font(Constants.Fonts.labelMedium)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.75))
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .padding(.top, 52)
                    Spacer()
                }
                .zIndex(999)
                .offset(y: networkMonitor.isConnected ? -UIScreen.main.bounds.height : 0)
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: networkMonitor.isConnected)
                .ignoresSafeArea()
            }
            .preferredColorScheme(colorScheme)
            .dynamicTypeSize(.large)
            .onOpenURL { url in
                GIDSignIn.sharedInstance.handle(url)
            }
        }
    }
    
    // MARK: - Supporting
    
    private var colorScheme: ColorScheme? {
        switch appearanceMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private func requestPushPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, error in
            if granted {
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
    }
    
    private func configureSegmentedControlAppearance() {
        UISegmentedControl.appearance().backgroundColor = UIColor(Constants.Colors.titleColor)
        UISegmentedControl.appearance().selectedSegmentTintColor = UIColor(Constants.Colors.coral.opacity(0.9))
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.foregroundColor: UIColor(Constants.Colors.coral)],
            for: .normal
        )
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.foregroundColor: UIColor(Constants.Colors.titleColor)],
            for: .selected
        )
    }
}
