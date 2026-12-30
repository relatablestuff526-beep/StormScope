# Building StormScope

## Requirements
- macOS with **Xcode 16.0+** (iOS 17.0+ SDK)
- Optional: **XcodeGen** (`brew install xcodegen`) to regenerate `StormScope.xcodeproj` from `project.yml`.

## Local Development Build (iOS Simulator — Free, Zero Signing)
```bash
cd StormScope
xcodegen generate   # optional if opening pre-generated StormScope.xcodeproj
xcodebuild build \
  -project StormScope.xcodeproj \
  -scheme StormScope \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination "platform=iOS Simulator,name=iPhone 16" \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO
```

## Running Tests
```bash
xcodebuild test \
  -project StormScope.xcodeproj \
  -scheme StormScope \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination "platform=iOS Simulator,name=iPhone 16" \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO
```

## Building on a Physical iPhone
1. Open `StormScope.xcodeproj` in Xcode.
2. Select both `StormScope` and `StormScopeWidgets` targets under **Signing & Capabilities**.
3. Choose your Apple ID (free Personal Team works for 7-day sideload testing) or paid Apple Developer Program team.
4. For **WidgetKit live shared data** between the main app and widget extension on real hardware, add the **App Groups** capability (`group.com.stormscope.app`) to both targets using your unique team-registered group identifier and update `StormScopeSharedConstants.appGroupID` and `StormConstants.appGroupIdentifier`.
5. No API keys, tokens, or backend servers are needed.

## Verification Status Note
The initial repository was authored in a Linux remote environment without Xcode or the iOS Simulator. All Swift files, JSON fixtures, offline bundles, `project.yml`, `Info.plist`, `PrivacyInfo.xcprivacy`, `project.pbxproj`, and meteorological math formulas were statically verified with Python checks. Final `xcodebuild` compilation and XCTest/XCUITest execution run on macOS via `.github/workflows/ios-ci.yml` (`macos-15-intel`).
