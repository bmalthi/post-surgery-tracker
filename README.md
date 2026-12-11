# PostSurgery (iPhone + Apple Watch)

**For anyone recovering from hip, knee, spine, shoulder, or other surgery who wants to see gradual day-to-day progress that's hard to feel in the moment.**

PostSurgery turns passive walking, activity, sleep, and optional Apple Watch vitals already recorded in Apple Health into clear recovery charts compared against your own pre-surgery baseline. Everything runs **100% on your device** — zero cloud servers, zero accounts, zero tracking, and zero ads.

PostSurgery is an informational personal wellness tracker only — it is **not a medical device** and does not provide medical advice, diagnosis, or treatment.

<p align="center">
  <img src="docs/screenshots/summary.png" alt="PostSurgery Summary 4-pillar recovery scorecard (sample data)" width="260" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/gait.png" alt="PostSurgery Movement Quality gait recovery charts (sample data)" width="260" />
</p>

## What It Tracks

- **Summary:** A unified 4-pillar recovery scorecard indexed to your pre-surgery baseline (`100%`), paired with KPI cards, gait and physiology mini-grids, 26-week distance trends, and recent pain/milestone logs.
- **Movement Quality:** Walking asymmetry, double support time, walking speed, step length, within-walk endurance & steady cadence (late-walk pace retention on walks ≥8 minutes), stair ascent/descent speed, and Apple Walking Steadiness (+ 6-Minute Walk).
- **Movement Volume:** Stride-calibrated walking breakdown (sustained walks, short focused walks, indoor walking, and running), real physical vs. raw Apple Health distance, Watch vs. iPhone implied stride audit, daytime sitting streaks & active hours (`8a–9p`), 26-week stacked distance, daily distance, steps, and exercise minutes.
- **Vitals & Rhythm:** Heart rate exertion spread (walking vs. resting HR), resting HR, HRV (SDNN), sleeping wrist temperature delta, VO₂ Max, sleep duration, time in daylight, and pain (`0–10`) & milestone check-ins.

## Features

- **Calibrated to You:** Automatically calibrates your sustained, short-walk, and indoor stride lengths, natural cadence, and Watch indoor factor from your recent 7-day motion history and pre-surgery step length (falling back to height or clinical defaults, with a post-op limp guard).
- **Full-Screen Landscape Charts:** Switch between `Surgery`, `L7`, `L28`, `1Y`, and `All` time windows with adaptive date axes (days, months with year markers, or years across multi-year history) and year-aware scrub tooltips. Tap any chart card to open it **full screen** and rotate to **landscape** for a wider view.
- **Watch-Optional & Customizable:** Set your procedure name, body side (`Left` / `Right` / `Bilateral` / `N/A`), surgery date, pre-op baseline window (`30`–`90` days), and Metric (`km, cm, °C`) or Imperial (`mi, in, °F`) units. Works great on iPhone alone, or with an Apple Watch for heart/HRV/wrist temperature metrics.
- **Gap-Safe Reminders:** Local sync reminders default to **Twice Weekly (Every 3 Days)** — with **Every 5 Days**, **Every 6 Days**, **Weekly**, and **Manual** options — plus a Day-5.8 backup alert so your rolling 7-day motion insights stay gap-free.
- **Shareable Exports & Device Migration:**
  - Export clean 3× Retina PNG chart cards and CSV summaries via the iOS Share Sheet for your doctor or physical therapist.
  - **Backup & Restore (`Setup → Backup & Restore`):** Export a single backup file (`PostSurgery-Backup-YYYY-MM-DD.json`) containing your profile, check-ins, calibration, and every buffered daily metric, and restore it on a new iPhone with **Merge** or **Replace** (also offered during first-run setup).
- **Apple Watch Companion:** Glanceable 4-pillar recovery ring, gait comparison vs. pre-op baseline, and 1-tap pain & milestone check-ins synced straight to your iPhone.

## What You Need

- **iPhone** running **iOS 17+** (carry your iPhone while walking for Apple Health gait metrics and 7-day motion insights).
- **Apple Watch** *(optional)* running **watchOS 10+** for resting/walking HR, HRV, sleeping wrist temperature, VO₂ Max, and wrist check-ins.

## Privacy & Support

- **Support & FAQ:** [Support Page](https://bmalthi.github.io/post-surgery-tracker/support.html) · [bourkeflat@gmail.com](mailto:bourkeflat@gmail.com)
- **Privacy Policy:** [Privacy Policy & Medical Disclaimer](https://bmalthi.github.io/post-surgery-tracker/privacy-policy.html)
- **Verify zero network activity:** Turn on **Settings → Privacy & Security → App Privacy Report** on your iPhone — under **App Network Activity**, PostSurgery shows zero contacted domains.

## Medical Disclaimer

PostSurgery is an informational personal wellness and activity tracker only. It is **not a medical device** and does not provide medical advice, diagnosis, or treatment. Always follow your surgeon's and physical therapist's guidance.

---

## For Developers (Building from Source)

- **Build requirements:** Xcode 16+ (targeting iOS 17.0+ and watchOS 10.0+), a paid Apple Developer account (required for the `com.apple.developer.healthkit` entitlement on a physical iPhone), and optionally [XcodeGen](https://github.com/yonaskolb/XcodeGen) if you modify `project.yml`.
- **Tech stack:** SwiftUI, Swift Charts, HealthKit (read-only), CoreMotion (`CMMotionActivityManager` + `CMPedometer`), WatchConnectivity, and `UNUserNotificationCenter`.
- **On-device storage & privacy manifests:** Buffered data is saved locally with `NSFileProtectionCompleteUntilFirstUserAuthentication`, and both targets include `PrivacyInfo.xcprivacy` manifests declaring zero data collection and zero tracking.
- **Setup:**
  1. Open `PostSurgeryTracker.xcodeproj` in Xcode (or edit `project.yml` and run `xcodegen generate`).
  2. Update `DEVELOPMENT_TEAM` and `PRODUCT_BUNDLE_IDENTIFIER` / `INFOPLIST_KEY_WKCompanionAppBundleIdentifier` for both `PostSurgeryTracker` and `PostSurgeryTrackerWatch` to match your own Apple Developer team and reverse-DNS bundle ID (and update the notification identifiers in `Sources/ReminderScheduler.swift` if you change the bundle ID).
  3. Select your physical **iPhone** and press **⌘R**.
  4. **Simulator Demo Mode:** On iOS Simulator without health sensors, accept the disclaimer during onboarding and tap **Use Sample 14-Month Demo Data** (or pass `--demo` as a launch argument) to explore all charts, full-screen landscape mode, and exports.
