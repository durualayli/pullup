//
//  AppDelegate.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/9/26.
//

import UIKit
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.set(token, forKey: "deviceToken")
        Task {
            try? await NetworkManager.shared.saveDeviceToken(token)
        }
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {}
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        let type = userInfo["type"] as? String
        
        var destination: Notification.Name = .navigateToFeed
        
        if type == "new_attendee" || type == "attendee_left" || type == "post_deleted" {
            destination = .navigateToPlans
        } else if type == "friend_request" || type == "friend_request_accepted" {
            destination = .navigateToFriends
        } else if type == "reaction" {
            destination = userInfo["photoId"] != nil ? .navigateToPulledUp : .navigateToFeed
        }
        
        PendingNavigation.pending = destination
        NotificationCenter.default.post(name: destination, object: nil)
        completionHandler()
    }
}

extension Notification.Name {
    static let navigateToPlans = Notification.Name("navigateToPlans")
    static let navigateToFriends = Notification.Name("navigateToFriends")
    static let navigateToFeed = Notification.Name("navigateToFeed")
    static let navigateToPulledUp = Notification.Name("navigateToPulledUp")
}

class PendingNavigation {
    static var pending: Notification.Name?
}
