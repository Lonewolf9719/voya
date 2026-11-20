import UIKit
import Flutter
import Firebase
import FirebaseMessaging
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Initialise Firebase (reads GoogleService-Info.plist automatically)
    FirebaseApp.configure()

    // FCM delegate — token & message handling
    Messaging.messaging().delegate = self

    // Local / foreground notification delegate
    UNUserNotificationCenter.current().delegate = self

    // Register for remote (APNs) notifications
    application.registerForRemoteNotifications()

    // Flutter plugin registry
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // Forward APNs device token to FCM so it can map APNs ↔ FCM token
  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    Messaging.messaging().apnsToken = deviceToken
    super.application(
      application,
      didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
    )
  }
}

// MARK: - MessagingDelegate
extension AppDelegate: MessagingDelegate {
  func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
    // The flutter firebase_messaging plugin handles this via the Dart side.
    // Broadcast locally in case any native code needs it.
    guard let token = fcmToken else { return }
    NotificationCenter.default.post(
      name: Notification.Name("FCMToken"),
      object: nil,
      userInfo: ["token": token]
    )
  }
}
