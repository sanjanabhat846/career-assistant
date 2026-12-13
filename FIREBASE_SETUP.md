# Firebase Setup Guide for Career Assistant

Career Assistant uses **Firebase Authentication** (Email/Password, Email Verification, Password Reset, Persistent Sessions), **Cloud Firestore** (`users/{uid}` and user subcollections), and **Firebase Storage** (`/users/{uid}/resumes/{resumeId}/{fileName}`).

FlutterFire CLI configuration for project **`career-assistant-3f127`** has already been generated in:
- `lib/firebase_options.dart` (`DefaultFirebaseOptions.currentPlatform`)
- `android/app/google-services.json`
- `android/settings.gradle.kts` & `android/app/build.gradle.kts` (`com.google.gms.google-services`)
- `firebase.json`

`lib/firebase_options.dart` contains **public** client Firebase app identifiers (not server secrets). Security is enforced by Firestore/Storage Security Rules (`firebase/firestore.rules`, `firebase/storage.rules`) and Firebase Authentication. **Never commit service-account private keys (`*firebase-adminsdk*.json`) or `backend/.env` files** — `.gitignore` explicitly blocks them while keeping `lib/firebase_options.dart` available for builds and CI/deployments.

---

## 1. Create a Firebase Project

1. Go to the [Firebase Console](https://console.firebase.google.com/).
2. Click **Add project** and follow the prompts to create a project (e.g., `career-assistant`).
3. Wait for provisioning to finish and open the project dashboard.

---

## 2. Enable Email/Password Authentication

1. In the left sidebar, open **Build → Authentication**.
2. Click **Get started**.
3. Under **Sign-in method**, select **Email/Password**.
4. Enable **Email/Password** (leave Email link optional) and click **Save**.

---

## 3. Create Cloud Firestore & Security Rules

1. In the left sidebar, open **Build → Firestore Database**.
2. Click **Create database**, select a region close to your users, and start in **Production mode**.
3. Open the **Rules** tab and publish the rules from [firebase/firestore.rules](firebase/firestore.rules) (or deploy via Firebase CLI: `firebase deploy --only firestore:rules`), which strictly restricts `users/{userId}` and its subcollections (`resumes`, `analysis_reports`, `resume_versions`, `activity`) to `request.auth.uid == userId`:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function isOwner(userId) {
      return request.auth != null && request.auth.uid == userId;
    }

    match /users/{userId} {
      allow read, write: if isOwner(userId);

      match /{subcollection}/{docId} {
        allow read, write: if isOwner(userId);
      }
    }
  }
}
```

---

## 3b. Enable Firebase Storage & Security Rules

1. In the left sidebar, open **Build → Storage** and click **Get started**.
2. Open the **Rules** tab and publish [firebase/storage.rules](firebase/storage.rules) (or `firebase deploy --only storage`), ensuring only the authenticated owner can read/write PDFs up to 10 MB under `/users/{userId}/resumes/{resumeId}/{fileName}`:

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /users/{userId}/resumes/{resumeId}/{fileName} {
      allow read, delete: if request.auth != null && request.auth.uid == userId;
      allow write: if request.auth != null
        && request.auth.uid == userId
        && request.resource.size <= 10 * 1024 * 1024
        && request.resource.contentType == 'application/pdf';
    }
    match /{allPaths=**} {
      allow read, write: if false;
    }
  }
}
```

---

## 3c. Optional Backend Token & Ownership Enforcement

In `backend/.env`, set:
```env
REQUIRE_AUTH=true
FIREBASE_WEB_API_KEY=your_firebase_web_api_key
```
When enabled, FastAPI verifies `Authorization: Bearer <Firebase ID Token>` and enforces that `X-User-Id` / `/{user_id}` matches the authenticated token's `uid` (returning `401` or `403` otherwise).

---

## 4. Configure Flutter Platforms

### Option A: Using FlutterFire CLI (Recommended)

1. Install the Firebase CLI and FlutterFire CLI:
   ```bash
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   ```
2. Sign in and generate `lib/firebase_options.dart` + native config files:
   ```bash
   firebase login
   flutterfire configure
   ```
3. Select your Firebase project and target platforms (Android, iOS, Web, macOS).
4. `lib/main.dart` automatically passes `DefaultFirebaseOptions.currentPlatform` into `FirebaseBootstrap.initialize(...)` so `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` runs once before `runApp(...)`.

---

### Option B: Manual Platform Configuration

#### Android
1. In Firebase Console → **Project settings → Your apps → Add app → Android**.
2. Register package name `com.example.career_assistant` (from `android/app/build.gradle.kts`).
3. Download `google-services.json` and place it at:
   `android/app/google-services.json`
4. Add the Google Services plugin in `android/settings.gradle.kts`:
   ```kotlin
   plugins {
       // ...
       id("com.google.gms.google-services") version "4.4.2" apply false
   }
   ```
5. Apply it in `android/app/build.gradle.kts`:
   ```kotlin
   plugins {
       id("com.android.application")
       id("kotlin-android")
       id("dev.flutter.flutter-gradle-plugin")
       id("com.google.gms.google-services")
   }
   ```
6. Ensure `minSdk` is at least `21` (Flutter 3.32's default `flutter.minSdkVersion` satisfies this).

#### iOS / macOS
1. In Firebase Console → **Project settings → Your apps → Add app → Apple**.
2. Register your bundle ID (check `ios/Runner.xcodeproj` / `macos/Runner/Configs/AppInfo.xcconfig`).
3. Download `GoogleService-Info.plist` and add it via Xcode to `ios/Runner/GoogleService-Info.plist` (and `macos/Runner/GoogleService-Info.plist` if targeting macOS).

#### Web / Desktop via `--dart-define` (No Committed Secrets)
You can pass your Firebase Web app options at run/build time without committing credentials:

```bash
flutter run -d chrome \
  --dart-define=FIREBASE_API_KEY=your_api_key \
  --dart-define=FIREBASE_APP_ID=your_app_id \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=your_sender_id \
  --dart-define=FIREBASE_PROJECT_ID=your_project_id \
  --dart-define=FIREBASE_AUTH_DOMAIN=your_project.firebaseapp.com \
  --dart-define=FIREBASE_STORAGE_BUCKET=your_project.appspot.com
```

---

## 5. Verify Your Setup

1. Run `flutter pub get`
2. Run `flutter analyze`
3. Run `flutter test`
4. Launch the app (`flutter run`) and create an account on the **Sign Up** tab.
5. Check your inbox for the verification email, click the link, tap **I've Verified — Continue**, and verify the `users/{uid}` document appears in Cloud Firestore.
