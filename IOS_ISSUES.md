# iOS App Store Rejection & Build Issues

1. **Google Maps API Key Placeholder:** `ios/Runner/AppDelegate.swift` still contains `"PLACE_HERE_GOOGLE_MAP_IOS_KEY"` instead of a valid iOS Google Maps API key.
2. **Missing Firebase Configuration:** `ios/Runner/GoogleService-Info.plist` is missing from the project, and `firebase_app_id_file.json` still points to the old template project (`egrocer-457a9`).
3. **Privacy Manifest Not Linked:** `ios/PrivacyInfo.xcprivacy` is in the wrong directory and is not linked to the Xcode `Runner` target, so it is excluded from the `.ipa` bundle.
4. **Missing Camera Permission:** `NSCameraUsageDescription` is missing in `ios/Runner/Info.plist`, which causes crashes and App Store rejection when camera access is triggered.
5. **Unnecessary Always Location Permission:** `ios/Runner/Info.plist` includes `NSLocationAlwaysAndWhenInUseUsageDescription` and `NSLocationAlwaysUsageDescription`, which Apple rejects without a valid background tracking use case.
6. **Generic / Inaccurate Permission Descriptions:** Location and `NSMicrophoneUsageDescription` strings in `Info.plist` use generic buyer-app template text, violating Apple Guideline 5.1.1.
7. **Unused Background Mode:** `fetch` is enabled under `UIBackgroundModes` in `Info.plist` without an active background fetch implementation.
8. **Template Bundle ID & Team ID:** `project.pbxproj` still uses `PRODUCT_BUNDLE_IDENTIFIER = com.wrteam.egrocer.seller` and `DEVELOPMENT_TEAM = 89C47N4UTZ` instead of the client's identifiers (`com.otwgrocers.seller`).
9. **Template App Name & URL Scheme:** `Info.plist` still has `eMarket Partner` as the app name and a template Google URL scheme under `CFBundleURLTypes`.
10. **iOS Storage Permission Bug:** `lib/helper/utils/generalMethods.dart` requests `Permission.storage` on iOS, which is unsupported on iOS and causes file/download operations to fail.
11. **iOS Deployment Target & App Version Mismatch:** `ios/Podfile` specifies `platform :ios, '15.0'` while `post_install`, `project.pbxproj`, and `AppFrameworkInfo.plist` target `16.0`, and `pubspec.yaml` still has `version: 1.0.0+1`.
