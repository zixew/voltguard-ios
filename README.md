# VoltGuard for iPhone & iPad (v3.1.0)

Battery charge monitor, unplug alerts, thermal status tracker, and Home/Lock Screen widgets for iOS and iPadOS.

## Core Capabilities
- **Target Charge Alerts & Apple Shortcuts**: Sends local alerts when your iPhone reaches 50% to 100%, with native `GetiOSBatteryStatusIntent` and `SetiOSChargeTargetIntent` Shortcuts actions.
- **Home Screen & Lock Screen Widgets (`VoltGuardWidget`)**: Displays estimated charge percentage, target limit, and thermal state in Small, Medium, Circular, and Rectangular widgets.
- **Live Power Flow & Thermal Monitor**: Shows estimated charger input, device load, net battery flow, and `ProcessInfo` thermal headroom across 5 clean tabs (`Overview`, `Alerts`, `Schedule`, `Theme`, `System`).
- **Custom Themes & Wallpapers**: Supports 4 built-in themes and custom photo backgrounds (including HEIC and iCloud photos) with downsampled caching.

## Quick Start
1. Download `VoltGuard-iOS.ipa` from [voltguard-mocha.vercel.app](https://voltguard-mocha.vercel.app/#download) or GitHub Releases.
2. Sideload via AltStore, Sideloadly, or Xcode Devices, then pick a target profile (`Mobility 100%`, `Balanced 80%`, `Longevity 70%`).
3. Add the VoltGuard widget to your Home Screen or Lock Screen for quick glance status.

## VoltGuard Ecosystem
- **macOS**: [zixew/voltguard](https://github.com/zixew/voltguard)
- **Windows 10/11**: [zixew/voltguard-windows](https://github.com/zixew/voltguard-windows)
