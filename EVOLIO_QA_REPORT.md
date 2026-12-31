# Evolio Engineering QA, Regression & Cleanup Report

- **Started:** 2026-12-31 13:32:20 +05:30 (IST)
- **Completed / Handover:** 2026-12-31 14:01:00 +05:30 (IST)
- **Repository:** `f:\AyushKumar\Ayush_TestProject\health_tracker`
- **Baseline Branch & HEAD:** `main` @ `f15503a2cf3ada9596904609706217695019698d`
- **Pre-existing Working Tree State (Before QA Edits):**
  - Modified: `frontend/android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java` (+5 lines `IntegrationTestPlugin`, later restored so release APK build succeeded cleanly)
  - Untracked: `EVOLIO_MARKETING_README.md` (21,384 bytes — preserved untouched)
  - Staged: none

---

## 1. Verdict: **READY FOR DEVICE TESTING** *(Static, Unit, Widget & Release APK Passing; Live Phone/iOS Runtime Pending)*

- **Backend REST & Service Tests (`npm test`):** **67 / 67 passed** across **15 suites** (`0` failures). Live Vercel API health check verified against `https://evolio-mu.vercel.app/api/v1/health` (`database: connected`, `cloudinaryConfigured: true`, `groqConfigured: true`). Notice `https://evolio.onrender.com` returned `Service Suspended` (`frontend/.env` already targets `https://evolio-mu.vercel.app/api/v1`).
- **Frontend Analyzer (`flutter analyze --no-pub`):** **0 errors**, **0 warnings** (including fixing 2 pre-existing warnings in `evopace_share_card_screen.dart` and `achievements_screen.dart`; only repo-wide Flutter 3.50 `package:flutter/material.dart` deprecation `info` notices remain).
- **Frontend Tests (`flutter test --reporter expanded`):** **39 / 39 passed** (`0` failures).
- **Release Android Build:** Compiled cleanly for `https://evolio-mu.vercel.app/api/v1` and copied to `C:\Users\Himanshi\Desktop\Evolio.apk` (`app-arm64-v8a-release.apk`, `32,063,222` bytes).
- **Honest Runtime Gaps:**
  - **Android Emulator (`Pixel_3-Ayush`, API 36.1):** Started via `emulator.exe` (`swiftshader_indirect`) but remained `adb device offline` after 3+ minutes (`Guest Angle is still unstable for API > 35`), so `integration_test/app_test.dart` could not run on a booted emulator; lingering QEMU process was stopped cleanly.
  - **iOS Runtime:** **UNVERIFIED** (Windows host has no Xcode/Simulator; static audit also found incomplete `frontend/ios/Runner/` scaffolding — missing `Runner.xcodeproj`, `AppDelegate.swift`, `NSLocation*`/`NSMotion*` keys in `Info.plist`, and UPI `LSApplicationQueriesSchemes`).

---

## 2. Screen & Route Matrix

| Page / Sheet | Platform | Scenario Covered | Test Method | Expected vs Actual | Result | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| Splash (`/splash`) | Flutter | Brand lockup, typing slogan, haptic & fast session hydrate | `WIDGET TEST` + `STATIC ONLY` | Matches (`3.40` haptic preserved; fast cached boot) | **PASS** | `widgets_theme_test.dart`, `splash_screen.dart` |
| Onboarding (`/onboarding`) | Flutter | Completion persistence & redirect gating | `STATIC ONLY` | Clean redirect via `app_router.dart` | **PASS** (static) | `app_router.dart`, `onboarding_screen.dart` |
| Login (`/login`) | Flutter | Responsive viewports (`320..412`), carousel loop, validation, error state | `WIDGET TEST` | 0 overflows, validates & submits cleanly | **PASS** | `login_screen_test.dart` |
| Register (`/register`) | Flutter | 2-step flow, Back input preservation, goal/body submission | `WIDGET TEST` | All 4 subtests pass | **PASS** | `register_screen_test.dart` |
| Home (`/home`) | Flutter | 7-day strip, tasks toggle, missed alerts, EvoPace summary, Nutrition card | `WIDGET TEST` (partial) + `STATIC ONLY` | ProgressRing, CalendarCell, Back-to-Home pass; full Home scroll static | **PASS** (partial device unrun) | `widgets_theme_test.dart`, `home_screen.dart` |
| Tasks (`/tasks`, `/tasks/:id`) | Flutter | Direct tasks without Plan, options sheet, detail screen, edit/delete sync | `STATIC ONLY` | Verified cache/mutation refresh & reminder reschedule | **PASS** (static) | `tasks_screen.dart`, `task_details_screen.dart` |
| Consistency (`/achievements`) | Flutter | Month navigation & streak calendar | `WIDGET TEST` (CalendarCell) + `STATIC ONLY` | Fixed `ref.refresh` analyzer warning | **PASS** (static) | `achievements_screen.dart` |
| EvoBite AI (`/scan`, `/scan/preview`, `/scan/result`) | Flutter | Instant quota decrement, cold-start cached `0/2` paywall gate, camera guard | `WIDGET TEST` + `STATIC ONLY` | `FoodScanScreen` immediately opens `EvoBiteLimitPaywall` at `0` cached; quota persists across restart | **PASS** | `widgets_theme_test.dart` (`+2` new tests) |
| Nutrition (`/nutrition`) | Flutter / Backend | `GAIN`/`LOSS`/`MAINTAIN` math parity, boundary floor (`40kg/120cm`), locked Pro gate | `WIDGET TEST` + Backend Unit | Aligned Dart & Node math (`1200 kcal`, `68g` protein); locked view responsive | **PASS** | `nutrition-and-alerts.test.js`, `widgets_theme_test.dart` |
| EvoPace (`/run`, `/run/live`, `/run/calendar`, Flex) | Flutter / Kotlin | Live GPS/step anti-double-count, `PodiumMedalBadge` (`medal_1..3`), Flex screen | `WIDGET TEST` (models) + `STATIC ONLY` | Removed `_videoHeight` warning; Kotlin sensor/service logic verified statically | **PASS** (device GPS unrun) | `PassiveStepCounter.kt`, `RunTrackingService.kt`, `evopace_share_card_screen.dart` |
| Evo Pass (`/premium` + UPI Sheet) | Flutter / Backend | Swipe-down sheet, `₹39/30d` & `₹299/365d`, dynamic savings % on override, UPI URI `@`, Terms/Privacy URLs | `WIDGET TEST` + Backend Unit | `₹39`/`₹299` toggle, override `Save 18%`, clean `pa` with literal `@`, honest manual UPI wording | **PASS** | `widgets_theme_test.dart`, `admin-and-payments.test.js` |
| Profile / Settings (`/profile`, `/profile/notifications`, `/profile/contact`) | Flutter | Minimal Evo Pass card, immediate notification channel resync, Back->Home | `WIDGET TEST` + `STATIC ONLY` | Light/Dark theme persistence across restart verified; notification resync immediate | **PASS** | `widgets_theme_test.dart`, `profile_screen.dart`, `notification_settings_screen.dart` |
| Admin (`/admin`, `/admin/users/:userId`) | Flutter / Backend | Monthly income 6-month Dec/Jan rollover, Alerts tags & sub-filters, `DELETED_USER`, Settings tab | `WIDGET TEST` (models/theme) + Backend Unit | `getDashboard` Dec->Jan tested; `DELETED_USER` serialized cleanly | **PASS** | `admin-and-payments.test.js`, `widgets_theme_test.dart` |
| iOS Target (`ios/Runner`) | iOS | Native channels, permissions, Info.plist, project build | `STATIC ONLY` | Incomplete `Runner` (`no AppDelegate.swift/.xcodeproj`), missing `NSLocation*`/`NSMotion*` plist keys | **UNVERIFIED (Runtime) / INCOMPLETE (Config)** | `ios/Runner/Info.plist`, `native_platform_service.dart` |

---

## 3. Today's 31 Dec Commits Regression Checklist

| Request / Commit | Target Files | Status | Notes / Remaining Work |
| --- | --- | --- | --- |
| `590567d` Optimize latency, steps, nutrition math, EvoPace/EvoBite | `nutrition.service.js`, `run.service.js`, `PassiveStepCounter.kt`, `evopace_*` | **COMPLETE** | Fixed remaining short/light protein boundary parity gap in `body_profile_sheet.dart`. Real device walk/GPS test still needed. |
| `57d5103` Remove custom pre-permission popups & EvoPace Settings row | `notification_settings_screen.dart`, `profile_screen.dart` | **COMPLETE** | Verified removed (`evolio_permission_prompt.dart` & EvoPace row absent). Native OS permissions require phone verification. |
| `033f5e1` Intercept Android back button on non-home tabs -> Home | `app_router.dart` | **COMPLETE** | Verified via `ShellRoute BackButtonListener` widget test + nested `_BackToHomeGuard`. |
| `035bfb6` Harden Android location callbacks, FGS start, camera lifecycle | `MainActivity.kt`, `RunTrackingService.kt`, `evobite_scan_screen.dart`, `evopace_live_screen.dart` | **COMPLETE** | Callback queue & camera release hardened statically. Runtime permission dialog flow needs device check. |
| `4297ab2` Finalize EvoBite camera & leaf icon design | `evo_brand_marks.dart` | **COMPLETE** | Custom vector `EvoBiteLogo` verified intact. |
| `656ea8f` Notification channels (sound/vib), instant toggles, splash haptic, Terms, brand logos | `local_notification_service.dart`, `notification_settings_screen.dart`, `splash_screen.dart`, `profile_sheets.dart`, `assets/branding/*.png` | **COMPLETE** | Fixed `notification_settings_screen.dart` so `resyncRemindersAndWidget()` fires immediately on toggle before network settle. Removed dead `showInstantTestNotification`. |
| `b96dc83` Admin redesign, monthly income, alert tags, Admin Settings, theme persistence, UPI `@`/GPay SVG | `admin_shell_screen.dart`, `admin.service.js`, `auth_provider.dart`, `payment_support_model.dart`, `gpay.svg` | **COMPLETE** | Added fake-clock Dec->Jan rollover test (`adminService.getDashboard`) — passes cleanly. |
| `149d818` Evo Pass reference sheet UI, ₹39 monthly / ₹299 yearly (`Save 30%+`), legal URLs, minimal Settings | `membership_screen.dart`, `app_router.dart`, `payment.service.js`, `profile_screen.dart`, `MainActivity.kt` | **COMPLETE** | Fixed hardcoded `'Save 30%+'` on config override -> dynamic calculation (`Save 18%` at `₹30/₹299`), replaced recurring billing wording with honest manual UPI wording, wired dynamic Settings card. |
| `f15503a` EvoBite AI instant quota sync, cold-start persistence & camera paywall gate | `evobite_provider.dart`, `evobite_scan_screen.dart`, `app_router.dart`, `food-analysis.service.js` | **COMPLETE** | Added `FoodScanScreen` widget test confirming cached `0`-remaining opens `EvoBiteLimitPaywall` immediately without camera. |

---

## 4. Bugs Found, Root Causes & Verified Fixes

| Priority | Defect & Reproduction | Root Cause | File : Line | Fix Applied | Regression Test & Retest Result |
| --- | --- | --- | --- | --- | --- |
| **P1 (Build Blocker)** | `flutter build apk --release` failed with `package dev.flutter.plugins.integration_test does not exist` | Dirty `GeneratedPluginRegistrant.java` included dev-only `IntegrationTestPlugin` from an earlier test run | `frontend/android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java:54` | Restored tracked file cleanly and regenerated via `flutter build apk --release` | `assembleRelease` & `--split-per-abi` **PASS** (0 errors) |
| **P1 (Config Accuracy)** | With override prices `PRO_PRICE_INR=30` & `PRO_YEARLY_PRICE_INR=299`, badge still showed `'Save 30%+'` even though actual saving vs monthly (`₹365/365d`) is ~18% | Backend & frontend hardcoded `'Save 30%+'` instead of deriving % from `(amountInr, durationDays, yearlyAmountInr, yearlyDurationDays)` | `backend/src/services/payment.service.js:37-65`; `frontend/lib/shared/models/payment_support_model.dart:112-123`; `profile_screen.dart:396` | Added `computeYearlySavingsLabel` / `effectiveSavingsLabel` on both backend and Flutter; hid pill when `<= 0%`; Settings badge reads live provider | `admin-and-payments.test.js` (+1 test) & `widgets_theme_test.dart` (+1 test) **PASS** |
| **P2 (Compliance / Copy)** | Evo Pass paywall displayed `"Billed every month"` / `"on monthly billing"` when payments are manual one-time UPI transfers | Reference copy used subscription billing terms | `frontend/lib/features/premium/membership_screen.dart:303,320,331,381` | Reworded to `"30 days · Manual UPI"`, `"₹.../mo eq. · 365 days"`, `"One-time manual UPI transfer (no auto-debit)"` | Verified in `MembershipScreen` widget test **PASS** |
| **P2 (Nutrition Parity)** | Short/light profile (`120 cm`, `40 kg`, `LOSS`) showed `77g` protein in Flutter `BodyProfileSheet` vs `68g` returned by backend API | `w < healthyMaxKg ? w : max(45, healthyMaxKg)` picked `45.0` instead of `min(w, max(45.0, healthyMaxKg))` | `frontend/lib/features/profile/body_profile_sheet.dart:93` (new top-level `computeAutoNutritionTargets`) | Aligned formula (`math.min(w, math.max(45.0, healthyMaxKg))` and min-`1200` clamp matching backend) | `nutrition-and-alerts.test.js` (+1) & `widgets_theme_test.dart` (+1) **PASS** (`68g`, `1200 kcal`) |
| **P2 (Notifications UX)** | Toggling Sound/Vibration/Privacy while offline or during slow server latency did not update scheduled local alarms immediately | `resyncRemindersAndWidget()` ran only after `await updatePreferences(patch)`; `daily_provider.dart` also gated reschedule on `current.plan != null` | `frontend/lib/features/profile/notification_settings_screen.dart:70-83`; `frontend/lib/shared/providers/daily_provider.dart:262-269` | Invoke `resyncRemindersAndWidget()` immediately after optimistic update (and resync if rolled back); fallback `planId` to `targetTask.planId` | `flutter test` **39/39 PASS** (alarm channel execution itself static/untested on device) |
| **P2 (Platform Safety)** | `NativePlatformService` invoked Android-only MethodChannels without `Platform.isAndroid` check on iOS/desktop | Missing `!kIsWeb && Platform.isAndroid` guard | `frontend/lib/core/services/native_platform_service.dart:14-60` | Added `_isAndroid` guard matching `HomeWidgetService` and `StridioNativeService` | `flutter analyze` & `flutter test` **PASS** |
| **P3 (Code Hygiene)** | `flutter analyze` emitted 2 warnings (`_videoHeight` unused field, `ref.refresh` unused result) | Leftover field & FutureProvider refresh call pattern | `evopace_share_card_screen.dart:206,275`; `achievements_screen.dart:43` | Removed `_videoHeight`; switched to `ref.invalidate` + `ref.read(calendarProvider.future)` | `flutter analyze` **0 warnings** |
| **OPEN (Unfixed Scope)** | Incomplete `ios/Runner/` project & permissions; Render API URL (`evolio.onrender.com`) suspended | Windows host lacks Xcode; backend production already moved to `evolio-mu.vercel.app` (`frontend/.env`) | `frontend/ios/Runner/Info.plist`; `frontend/.env` | Built release APK explicitly against verified live `https://evolio-mu.vercel.app/api/v1`; documented iOS gaps without inventing `.xcodeproj` | `Invoke-RestMethod` verified Vercel health `200 OK`; iOS **UNVERIFIED** |

---

## 5. CLEANUP Ledger (Verified Dead Items Removed & Measured Sizes)

### Removed Items
| Removed Item | Proof Unused | Source Size Saved | Retest Result |
| --- | --- | --- | --- |
| `frontend/lib/shared/models/plan_model.dart` | Zero references in `frontend/lib` outside `plans_provider.dart`; zero test imports | **1,932 bytes** (1 file deleted) | `flutter analyze` + `flutter test` (39/39) + `assembleRelease` **PASS** |
| `plansProvider`, `PlansNotifier`, `planFilterStatusProvider`, `selectedPlanIdProvider`, `activePlanProvider`, `planDetailsProvider`, `planTasksProvider` in `plans_provider.dart` & `selectedPlanIdProvider` link in `achievements_provider.dart` | Retired with Direct Tasks (`590567d`/earlier UI); 0 UI/test callers (`achievementPlanIdProvider` now `null` cleanly) | ~3,700 bytes source trimmed | `flutter analyze` + `flutter test` (39/39) **PASS** |
| 8 unused derived providers (`totalTasksCountProvider`..`planCompletionPercentageProvider`) in `daily_provider.dart` | Repo-wide `Select-String` returned 0 callers outside `daily_provider.dart` | ~1,400 bytes source trimmed | `flutter analyze` + `flutter test` (39/39) **PASS** |
| `showInstantTestNotification(...)` in `local_notification_service.dart` | Removed UI button in `656ea8f`; 0 callers in `lib/` or `test/` | ~750 bytes source trimmed | `flutter analyze` + `flutter test` (39/39) **PASS** |
| `presetPlanDurations`, `maxPlanDurationDays` in `app_constants.dart` | Repo-wide `Select-String` returned 0 callers in `lib/` or `test/` | ~110 bytes source trimmed | `flutter analyze` + `flutter test` (39/39) **PASS** |
| `_videoHeight` field in `evopace_share_card_screen.dart` | Write-only (`unused_field` warning; only `_videoWidth` read during export) | ~50 bytes source trimmed | `flutter analyze` **0 warnings** |

### Size Comparison (Source / Assets vs Release Package)
- **Source & Assets (Measured):**
  - `frontend/lib`: `102 files, 1,599,373 bytes` -> **`101 files, 1,593,229 bytes`** (`-6,144` bytes net including new parity helpers & bugfixes)
  - `frontend/assets`: `18 files, 7,272,279 bytes` -> **unchanged** (`18 files, 7,272,279 bytes`)
  - `frontend/android/app/src`: `31 files, 181,392 bytes` -> **unchanged** (`31 files, 181,392 bytes`)
  - `backend/src`: `96 files, 301,483 bytes` -> **`96 files, 302,084 bytes`** (`+601` bytes for `computeYearlySavingsLabel`)
- **App Package Size (Same Mode & ABI Comparison — `release` `arm64-v8a`):**
  - Baseline `app-release.apk` (12:12 PM IST single-ABI release baseline): `32,222,508 bytes`
  - Post-cleanup `app-arm64-v8a-release.apk` (copied to `C:\Users\Himanshi\Desktop\Evolio.apk`): **`32,063,222 bytes`** (**-159,286 bytes**, despite additional paywall/admin fixes)
  - Post-cleanup split `armeabi-v7a` (`30,128,490 bytes`), `x86_64` (`33,449,860 bytes`), and fat universal `app-release.apk` (`75,268,796 bytes`) also verified.

### Retained & Uncertain Candidates (Do Not Delete Without Explicit Review)
- **Retained explicitly per user request (`656ea8f`):** `frontend/assets/branding/evolio_logo.png` (74,652 B) and `frontend/assets/branding/evolio_pro_logo.png` (90,609 B) — explicitly requested to be stored in `assets/`.
- **Retained (dynamically referenced):** `frontend/assets/branding/medal_1.png`, `medal_2.png`, `medal_3.png` — loaded via `'assets/branding/medal_$safeRank.png'` in `PodiumMedalBadge`.
- **Retained (`frontend/assets/login/*.png` ~6.12 MB):** Large login carousel background images — converting to `.webp` could save ~4–5 MB of APK size in a future visual compression pass (kept untouched to preserve exact pixels/design).
- **Retained (Backend API / Legacy Routes):** `backend/src/routes/plan.routes.js`, `plan.controller.js`, `plan.service.js`, `plan.validator.js`, `PRESET_PLAN_DURATIONS` (`constants/index.js`) — retained for backward compatibility with existing plan-scoped tasks in MongoDB and external API consumers.
- **Retained (Test Contract):** `LocalPreferencesService.getSelectedPlanId` / `setSelectedPlanId` (`widgets_theme_test.dart:674,677`).

---

## 6. Commands Run, Test Counts & Next Steps

- `npm test` (`backend/`): **67 passed, 0 failed, 15 suites** (`8.85s`)
- `flutter analyze --no-pub` (`frontend/`): **0 errors, 0 warnings**
- `flutter test --reporter expanded` (`frontend/`): **39 passed, 0 failed** (`~14s`)
- `flutter build apk --release --dart-define=APP_NAME=Evolio --dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://evolio-mu.vercel.app/api/v1`: **PASS** (`75,268,796 bytes` universal)
- `flutter build apk --release --split-per-abi --no-pub --dart-define=APP_NAME=Evolio --dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://evolio-mu.vercel.app/api/v1`: **PASS** (`32,063,222 bytes` `arm64-v8a` -> `C:\Users\Himanshi\Desktop\Evolio.apk`)
- `Invoke-RestMethod https://evolio-mu.vercel.app/api/v1/health`: **200 OK** (`database: connected`)
- **Skipped Checks:** Physical Android phone & live emulator UI run (`emulator-5554` offline on SwiftShader API 36.1), iOS Xcode runtime (`Windows` host), live paid Groq scan / real UPI money transfer / live user deletion (per safety rules).
