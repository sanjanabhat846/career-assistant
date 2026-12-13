# Installation Guide

This guide covers setting up **Career Assistant** locally for development and testing.

---

## Prerequisites

- **Flutter SDK**: `3.32.x` or compatible Dart SDK `>=3.0.0 <4.0.0` (verified with Flutter `3.32.8`).
- **Python**: `3.11+` (verified with Python `3.11.9`).
- **Web Browser**: Google Chrome (for `flutter run -d chrome` and `flutter build web`).
- **Firebase Project** (optional for local offline parsing/matching tests, required for Auth/Firestore/Storage): See [FIREBASE_SETUP.md](../FIREBASE_SETUP.md).
- **LLM API Key** (OpenAI, Google Gemini, Anthropic, or OpenAI-compatible): Required for live AI analysis, rewrite suggestions, and interview prep endpoints.

---

## 1. Clone the Repository

```bash
git clone <your-repository-url>
cd career-assistant
```

---

## 2. Backend Setup (FastAPI)

See [backend/README.md](../backend/README.md) for detailed instructions. Quick setup:

```bash
cd backend
python -m venv .venv
```

Activate the virtual environment:

- **Windows PowerShell**:
  ```powershell
  .venv\Scripts\Activate.ps1
  ```
- **macOS / Linux**:
  ```bash
  source .venv/bin/activate
  ```

Install dependencies and configure environment variables:

```bash
pip install -r requirements.txt
cp .env.example .env
```

Edit `backend/.env` and set your `LLM_PROVIDER`, `LLM_API_KEY`, and `LLM_MODEL` (see [ENVIRONMENT_VARIABLES.md](ENVIRONMENT_VARIABLES.md)). Start the server:

```bash
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Verify it is running at `http://localhost:8000/health`.

---

## 3. Flutter Frontend Setup

From the project root:

```bash
flutter doctor
flutter pub get
```

Verify static analysis and tests:

```bash
flutter analyze
flutter test
```

---

## 4. Firebase Configuration

Follow [FIREBASE_SETUP.md](../FIREBASE_SETUP.md) to:

1. Enable **Email/Password Authentication**.
2. Create **Cloud Firestore** and deploy [firebase/firestore.rules](../firebase/firestore.rules).
3. Enable **Firebase Storage** and deploy [firebase/storage.rules](../firebase/storage.rules).
4. Supply Firebase configuration via `flutterfire configure` (`lib/firebase_options.dart`, `google-services.json`, `GoogleService-Info.plist`) or `--dart-define` flags (for Web).

---

## 5. Run & Build

### Run on Web (Chrome)

```bash
flutter run -d chrome \
  --dart-define=ANALYZER_API_URL=http://localhost:8000 \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_AUTH_DOMAIN=... \
  --dart-define=FIREBASE_STORAGE_BUCKET=...
```

### Build Production Web Bundle

```bash
flutter build web --dart-define=ANALYZER_API_URL=https://your-backend-host
```

Output is generated in `build/web/`.

### Build Android Debug APK

```bash
flutter build apk --debug
```

Output is generated at `build/app/outputs/flutter-apk/app-debug.apk`. (When running against a local backend from Android Emulator, pass `--dart-define=ANALYZER_API_URL=http://10.0.2.2:8000`.)

> **Note on Desktop & Apple Builds:** Check [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) regarding `flutter_localizations` `intl` constraints and Firebase Windows/Linux native support.
