# VoltGuard for iOS

**VoltGuard iOS v2.0.4** — Live liquid battery cell companion for iPhone & iPad featuring 5-tab Liquid Glass navigation, Alert & Webhook Target (`60%/80%/90%/100%`), automatic 2-Way Smart-Plug Webhooks, Apple Shortcuts Automation Guide, 6-Check System Diagnostics Self-Test, and Contact Support.

## Important iOS Sandbox Note
iOS does not allow third-party apps to physically cut charger power. On **iPhone 15+**, enable Apple's native 80% Limit in *Settings -> Battery -> Charging*. On **all iPhones (including iPhone 12)**, VoltGuard iOS fires **local alerts** and triggers **2-Way Smart-Plug Webhooks** automatically at your target percentage and Sailing floor.

## Key Features
- **5-Tab Interface**: `Overview`, `Alerts & Limits`, `Schedule`, `Appearance` (4 Studio Themes + custom bounded gallery wallpaper), and `System` (Diagnostics + Updates + Support).
- **2-Way Smart-Plug Webhooks & Shortcuts**: Auto-fires `chargeOffWebhookURL` at target limit and `chargeOnWebhookURL` at Sailing floor.
- **Contact Support**: Attach photos/videos from your gallery with one-tap iOS device diagnostics.

## Build, Test & Sideload
```bash
swift test
xcodebuild test -project VoltGuard.xcodeproj -scheme VoltGuard -destination 'id=<DEVICE_UDID>'
```
Download `VoltGuard-iOS.ipa` from https://voltguard-mocha.vercel.app/#download and install via **AltStore**, **Sideloadly**, or **Xcode Devices**.
