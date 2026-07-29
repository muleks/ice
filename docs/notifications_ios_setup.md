iOS Push Notification setup for Farm Gate App

Steps:

1. Add Firebase config
   - Download `GoogleService-Info.plist` from the Firebase Console for your iOS app.
   - In Xcode, right-click the Runner/Runner folder and `Add Files to "Runner"...`, select `GoogleService-Info.plist`.

2. APNs credentials
   - In Apple Developer portal, create an APNs Auth Key (p8) under "Certificates, Identifiers & Profiles" → Keys.
   - Download the key and note the Key ID and Team ID.
   - In Firebase Console → Project Settings → Cloud Messaging, upload the APNs key (.p8) and enter the Key ID and Team ID.

3. Xcode capabilities
   - Open the Runner project in Xcode.
   - Select the Runner target → Signing & Capabilities.
   - Add `Push Notifications` capability.
   - Add `Background Modes` capability and enable `Remote notifications`.

4. Request permissions in app
   - The app must request notification permissions at runtime. The existing `NotificationService` handles local notification setup; ensure you also request permissions using `FirebaseMessaging.instance.requestPermission()` where appropriate.

5. Testing
   - Use the FCM token printed by the app (`FirebaseMessaging.instance.getToken()`) and send a test message from Firebase Console.
   - For terminated app, include `notification` payload in the message so iOS displays it when the app is closed.

Notes:
- iOS requires proper APNs configuration; data-only messages may not be delivered when the app is terminated.
- For more advanced background processing, consider implementing `BGTask` APIs or server-side logic.
