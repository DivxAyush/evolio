# evolio.

**Become better. Every day.**  
*Plan. Follow. Achieve.* — By Trivon.

Evolio is a personal improvement mobile application built with **Flutter + Riverpod** and a pure JavaScript **Node.js + Express.js + MongoDB** REST API, featuring private **Cloudinary** image storage, device-local notifications, and **Groq AI** food photograph nutritional estimation.

---

## Table of Contents

- [Project Overview](#project-overview)
- [Technology Stack](#technology-stack)
- [Folder Structure](#folder-structure)
- [Requirements](#requirements)
- [Backend Setup (MongoDB, Cloudinary, Groq)](#backend-setup)
- [Frontend Setup & Configuration](#frontend-setup--configuration)
- [Authentication & Security](#authentication--security)
- [Local Notifications](#local-notifications)
- [Physical Device & Android Wireless Debugging](#physical-device--android-wireless-debugging)
- [Running Tests](#running-tests)
- [Production Deployment Requirements](#production-deployment-requirements)
- [Known Limitations & Verification Status](#known-limitations--verification-status)
- [Troubleshooting](#troubleshooting)

---

## Project Overview

Evolio helps users create duration-based personal plans (nutrition, habits, study, reading, hydration, fitness, or lifestyle routines), define recurring **Food** and **Daily Habit** tasks, complete them day by day, and track long-term consistency on an achievement calendar:

- **Green (`ACHIEVED`)**: All applicable tasks for a past calendar day were completed.
- **Red (`MISSED`)**: One or more applicable tasks for a past calendar day were missed.
- **Neutral**: Current date, future dates, and dates with zero applicable tasks remain neutral (no Yellow/Orange state).
- **Historical Integrity**: Task definitions are versioned (`TaskVersion`) with `effectiveFromDate` / `effectiveToDate` and `DailyTask.taskSnapshot`, so future edits or archival never rewrite historical denominators.

---

## Technology Stack

### Mobile Frontend (`frontend/`)
- **Flutter** (Dart with sound null safety)
- **State Management**: `flutter_riverpod` (`NotifierProvider`, `AsyncNotifierProvider`, derived selectors)
- **Routing**: `go_router` with `StatefulShellRoute.indexedStack` and custom capsule `FloatingTabBar`
- **Networking**: `dio` with single-flight JWT refresh interceptor & error mapping
- **UI & Design**: Bundled `Manrope` typography, `lucide_icons_flutter`, `flutter_animate`, `flutter_svg`, Light & Dark `ThemeExtension` tokens
- **Storage**: `flutter_secure_storage` (JWT tokens) & `shared_preferences` (theme, onboarding, selected plan)
- **Media & Camera**: `camera`, `image_picker`, `flutter_image_compress`, `cached_network_image`
- **Notifications**: `flutter_local_notifications`, `timezone`, `flutter_timezone`

### Backend (`backend/`)
- **Runtime**: Node.js (ESM `"type": "module"`, pure `.js` — zero TypeScript)
- **Web Framework**: Express.js, Helmet, CORS, Express Rate Limit
- **Database**: MongoDB with Mongoose
- **Validation**: Zod (request bodies, query params, ObjectIds, and Groq JSON responses)
- **Auth**: Argon2id (`argon2`), JWT access tokens, rotating SHA-256 hashed refresh tokens
- **Media Pipeline**: Multer v2 memory storage, Sharp validation/resizing/EXIF stripping, Cloudinary authenticated delivery + private backend proxy stream
- **AI**: Groq SDK (`groq-sdk`) using `meta-llama/llama-4-scout-17b-16e-instruct` (vision + JSON mode) with atomic daily user & global quota reservation
- **Dates**: Luxon for IANA timezone local calendar arithmetic

---

## Folder Structure

```text
health_tracker/
├── backend/
│   ├── src/
│   │   ├── config/          # env.js, database.js, cloudinary.js, groq.js
│   │   ├── constants/       # Categories, statuses, media/food constants
│   │   ├── controllers/     # auth, user, plan, task, daily, achievement, food, notification, media
│   │   ├── jobs/            # Reconciliation & orphan media cleanup helpers
│   │   ├── middleware/      # auth, validate (Zod), upload (Multer), rate-limit, error
│   │   ├── models/          # User, Plan, Task, TaskVersion, DailyTask, Achievement, Media, AiUsage, RefreshToken
│   │   ├── repositories/    # Mongoose data access helpers
│   │   ├── routes/          # /api/v1 REST routes
│   │   ├── services/        # Business logic (reconciliation, versioning, media, Groq food analysis)
│   │   ├── utils/           # Luxon date helpers, redacted logger, error classes
│   │   ├── validators/      # Zod schemas
│   │   ├── app.js
│   │   └── server.js
│   ├── tests/               # Node test runner suites (node --test)
│   ├── .env.example
│   └── package.json
├── frontend/
│   ├── android/             # AndroidManifest, adaptive icon, Gradle config
│   ├── ios/                 # Runner Info.plist permissions
│   ├── assets/
│   │   ├── branding/        # evolio_logo.svg
│   │   └── fonts/           # Bundled Manrope Regular, Medium, SemiBold, Bold
│   ├── lib/
│   │   ├── app/             # app.dart, app_router.dart, app_bootstrap.dart
│   │   ├── core/            # config, constants, errors, network, notifications, storage, theme, utils, validators
│   │   ├── features/        # splash, onboarding, auth, home, plans, tasks, achievements, food_scan, profile
│   │   ├── shared/          # models, providers, widgets
│   │   └── main.dart
│   ├── test/
│   ├── integration_test/
│   ├── .env.example
│   └── pubspec.yaml
├── design-references/       # Non-sensitive UI reference composites
├── .gitignore
└── README.md
```

---

## Requirements

- **Node.js**: `>= 20.0.0` (tested on Node v24.17.0 & npm 11.13.0)
- **MongoDB**: MongoDB Atlas or local `mongod` instance
- **Flutter SDK**: Stable Flutter SDK (`>= 3.24` / Dart `>= 3.4.0`)
- **Android Studio / Xcode**: Required to build and run on Android/iOS simulators or physical devices
- **Accounts**: Cloudinary account & Groq API key

---

## Backend Setup

1. Navigate to `backend/` and install dependencies:
   ```bash
   cd backend
   npm install
   ```

2. Create `backend/.env` from `backend/.env.example`:
   ```bash
   cp .env.example .env
   ```

3. Configure all required environment variables in `backend/.env`:
   - `MONGODB_URI`: Your MongoDB connection string.
   - `JWT_ACCESS_SECRET` & `JWT_REFRESH_SECRET`: Two distinct random secrets (at least 32 characters each).
   - `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET`: From your Cloudinary dashboard. Ensure **Authenticated** image delivery is enabled on your Cloudinary account (`CLOUDINARY_DELIVERY_TYPE=authenticated`).
   - `GROQ_API_KEY`: From Groq Console (`https://console.groq.com`).
   - `GROQ_MODEL`: Default is `meta-llama/llama-4-scout-17b-16e-instruct` (vision-capable with JSON output).

4. Start the backend in development mode (Nodemon):
   ```bash
   npm run dev
   ```
   Or for production:
   ```bash
   npm start
   ```

5. Verify health check:
   ```bash
   curl http://localhost:5000/api/v1/health
   ```

---

## Frontend Setup & Configuration

1. Verify your Flutter toolchain:
   ```bash
   flutter doctor
   flutter devices
   ```

2. Install Dart/Flutter packages:
   ```bash
   cd frontend
   flutter pub get
   ```

3. Copy `frontend/.env.example` to `frontend/.env` for reference, and pass configuration using `--dart-define` when running Flutter (do **not** put backend secrets in Flutter):
   ```bash
   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5000/api/v1 --dart-define=APP_ENV=development
   ```
   - For Android Emulator pointing to localhost on the host computer: `http://10.0.2.2:5000/api/v1` (this is the default).
   - For a physical phone on the same Wi-Fi network: replace `192.168.1.10` with your computer's LAN IPv4 address (`ipconfig` on Windows).

4. Useful Flutter CLI shortcuts while running:
   - `r` — Hot Reload
   - `R` — Hot Restart
   - `q` — Quit

---

## Authentication & Security

- Passwords are hashed with **Argon2id** (minimum 8 chars, maximum 128 chars; whitespace preserved, never trimmed).
- Access tokens expire quickly (`15m` by default). Refresh tokens (`7d`) are stored as SHA-256 hashes in MongoDB `RefreshToken` and rotated atomically on every `/api/v1/auth/refresh` call (with reuse detection revoking active user sessions).
- Private media (`/api/v1/media/:mediaId/access` and `/api/v1/media/:mediaId/content`) enforces authenticated ownership checks on every request.

---

## Local Notifications

- Implemented purely on-device using `flutter_local_notifications`, `timezone`, and `flutter_timezone` (no Firebase or push server).
- Task reminders are scheduled inside a bounded rolling window (up to 21 days) strictly within `[plan.startDate, plan.endDate]`.
- Completing a task cancels today's remaining reminder without cancelling future days; undoing completion reschedules today's reminder if its time has not passed.
- **Platform limitations**:
  - Android devices with aggressive battery optimization or force-stop may suppress background alarms until the app is reopened.
  - iOS enforces a 64-pending local notification cap; therefore Evolio uses a rolling scheduling window that refreshes whenever the app launches or resumes. Long-duration plans require periodic app opens to top up future notification slots beyond the rolling window.

---

## Physical Device & Android Wireless Debugging

1. Ensure both your computer and Android phone are on the same local Wi-Fi network.
2. On Windows, find your computer's IPv4 address:
   ```powershell
   ipconfig
   ```
3. Enable **Developer Options** -> **Wireless debugging** on your Android device, then pair via Android Studio or ADB:
   ```bash
   adb pair <device-ip>:<pairing-port>
   adb connect <device-ip>:<connect-port>
   flutter devices
   ```
4. Ensure `backend/.env` has `HOST=0.0.0.0` and port `5000` is allowed in Windows Defender Firewall for Private networks.
5. Start backend (`npm run dev`), then run Flutter with your computer's LAN IP:
   ```bash
   flutter run --dart-define=API_BASE_URL=http://<YOUR_LAN_IP>:5000/api/v1
   ```
   *(Debug builds enable `usesCleartextTraffic=true` via Gradle manifest placeholder for local HTTP development; release builds set `usesCleartextTraffic=false`.)*

---

## Running Tests

### Backend Tests
```bash
cd backend
npm test
```
Runs `node --test tests/**/*.test.js` covering:
- Auth, Plan, Task, and Completion Zod validation
- Date boundaries, leap-year calendars, IANA timezone conversions
- Next-day achievement reconciliation, zero-task neutrality, and streak calculations
- Task versioning on content edits, immediate reminder updates, and task archival integrity
- Sharp image decoding/resizing/rejection
- Groq food response validation, backend macro total recalculation, and atomic daily quota checks
- Express HTTP route integration checks via Supertest

### Flutter Tests
```bash
cd frontend
flutter analyze
flutter test
```

---

## Production Deployment Requirements

- Terminate TLS/HTTPS in front of Express (reverse proxy / cloud load balancer) and enforce `https://` for `API_BASE_URL`.
- Set `NODE_ENV=production`, strong unique 32+ character `JWT_ACCESS_SECRET` and `JWT_REFRESH_SECRET`, and an explicit `CORS_ORIGIN`.
- Configure production MongoDB (replica set recommended for multi-document transactions), Cloudinary authenticated delivery, and Groq API credentials.
- Configure Android release signing in `frontend/android/app/build.gradle.kts` instead of the debug keystore before publishing to Google Play.

---

## Known Limitations & Verification Status

- **Backend tests**: Verified locally with Node.js v24.17.0 (`npm test`, 32/32 passing) using mocked Mongoose/Groq/Cloudinary calls for unit/integration isolation.
- **Not verified at runtime in this environment**:
  - Live MongoDB database persistence, live Cloudinary asset upload/destruction, and live Groq Vision API responses (no database server or service credentials were provisioned in this workspace).
  - Flutter compilation (`flutter pub get`, `flutter analyze`, `flutter test`), Android/iOS builds, physical camera preview, and device local notifications (Flutter SDK and Android SDK were not installed in this environment).

---

## Troubleshooting

- **Flutter device cannot reach backend**: Verify `HOST=0.0.0.0` in `backend/.env`, confirm you are passing your LAN IP (not `localhost` or `127.0.0.1`) via `--dart-define=API_BASE_URL=...`, and allow Node.js through Windows Firewall.
- **`CLOUDINARY_NOT_CONFIGURED` or `GROQ_NOT_CONFIGURED`**: Populate the corresponding keys in `backend/.env` and restart the server.
- **Notifications not firing on Android**: Confirm `POST_NOTIFICATIONS` permission is granted in Android App Settings and check device battery optimization settings for Evolio.
