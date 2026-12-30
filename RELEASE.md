# Releasing & Packaging StormScope

## Honest Code-Signing & IPA Requirements
- **Unsigned `.ipa` files cannot be installed on standard, unmodified iOS devices.**
- StormScope **never** embeds fabricated certificates, stolen provisioning profiles, or third-party enterprise keys.
- The included GitHub Actions workflow (`.github/workflows/ios-ci.yml`) runs on `macos-15-intel` and produces an **unsigned iOS Simulator bundle archive** (`dist/StormScope-iOS-Simulator-YYYYMMDD.zip`) plus SHA-256 checksums (`CHECKSUMS.sha256`).

## Creating a Signed Device `.ipa` (Requires Your Own Apple Developer Account)
1. Configure a valid Apple Distribution / Ad-Hoc / Development certificate and provisioning profiles matching:
   - `com.stormscope.app` (or your bundle ID)
   - `com.stormscope.app.widgets`
2. Configure matching App Groups (`group.com.stormscope.app` or your group ID) on both targets.
3. Archive in Release mode:
```bash
xcodebuild archive \
  -project StormScope.xcodeproj \
  -scheme StormScope \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath build/StormScope.xcarchive
```
4. Export using your `ExportOptions.plist`:
```bash
xcodebuild -exportArchive \
  -archivePath build/StormScope.xcarchive \
  -exportPath dist \
  -exportOptionsPlist ExportOptions.plist
```
5. Generate integrity checksums:
```bash
./scripts/generate_checksums.sh
shasum -a 256 dist/StormScope.ipa > dist/StormScope.ipa.sha256
```

## Verifying Integrity Checksums
```bash
shasum -a 256 -c CHECKSUMS.sha256
# or on Linux:
sha256sum -c CHECKSUMS.sha256
```
