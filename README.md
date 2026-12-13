# Career Assistant

An AI-powered Resume Analyzer, ATS Compatibility Checker, Career Roadmap Planner, Interview Coach, and A4 PDF Resume Builder built with **Flutter**, **Python FastAPI**, and **Firebase** (Authentication, Cloud Firestore, Firebase Storage).

---

## Architecture Overview

- **Flutter Client (`lib/`)**: Responsive Material 3 UI supporting **Home**, **Resume Analysis**, **Career Hub**, **Profile**, and **Settings** tabs, complete light/dark themes, multi-language localization (`en`, `hi`, `es`), accessible text scaling (`1.0x–1.3x`), and reduced-motion preferences.
- **Python FastAPI Backend (`backend/`)**: Provider-agnostic LLM integration (`openai`, `gemini`, `anthropic`, `openai_compatible`), deterministic ATS pre-checks, evidence-based skill-gap scoring, job recommendations, career roadmaps, and Firebase ID-token / ownership verification (`auth_guard.py`).
- **Firebase Cloud Services (`firebase/`)**: Email/Password Authentication, email verification gate, password reset, Cloud Firestore (`users/{uid}` and subcollections `resumes`, `analysis_reports`, `resume_versions`, `activity`), and Firebase Storage (`/users/{uid}/resumes/{resumeId}/{fileName}`) guarded by strict owner-only security rules.

---

## Security & Grounding Principles

- **Zero Committed Secrets**: External LLM keys and Job API credentials reside strictly in `backend/.env` (never in Flutter code). Firebase client options are supplied via `--dart-define` or untracked `flutterfire configure` outputs.
- **No Fake AI Analysis**: When `LLM_API_KEY` is not set, LLM-backed backend endpoints return HTTP `503` (`llm_not_configured`) and the UI displays an explicit banner rather than fabricating scores or feedback.
- **Strict Factual Preservation**: AI analysis, skill-gap evaluation, resume rewrites, and interview questions operate strictly on supplied resume text without inventing skills, dates, degrees, or metrics.
- **User Isolation**: Firestore rules, Storage rules, client-side ownership checks, and optional FastAPI Bearer token + `X-User-Id` verification isolate every record strictly per authenticated user `uid`.

---

## Documentation Index

- **Installation Guide:** [docs/INSTALLATION.md](docs/INSTALLATION.md)
- **Firebase Configuration Guide:** [FIREBASE_SETUP.md](FIREBASE_SETUP.md)
- **Backend Setup Guide:** [backend/README.md](backend/README.md)
- **API Documentation:** [docs/API_DOCUMENTATION.md](docs/API_DOCUMENTATION.md)
- **Environment Variable Documentation:** [docs/ENVIRONMENT_VARIABLES.md](docs/ENVIRONMENT_VARIABLES.md)
- **Feature Documentation:** [docs/FEATURES.md](docs/FEATURES.md)
- **Testing Report:** [docs/TESTING_REPORT.md](docs/TESTING_REPORT.md)
- **Known Limitations:** [docs/KNOWN_LIMITATIONS.md](docs/KNOWN_LIMITATIONS.md)

---

## Quick Start

### 1. Run the FastAPI Backend

```bash
cd backend
python -m venv .venv
# Windows PowerShell: .venv\Scripts\Activate.ps1
# macOS / Linux:      source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
# Edit backend/.env with LLM_PROVIDER, LLM_API_KEY, and LLM_MODEL
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

### 2. Run the Flutter Frontend (Web)

```bash
flutter pub get
flutter run -d chrome \
  --dart-define=ANALYZER_API_URL=http://localhost:8000 \
  --dart-define=FIREBASE_API_KEY=your_api_key \
  --dart-define=FIREBASE_APP_ID=your_app_id \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=your_sender_id \
  --dart-define=FIREBASE_PROJECT_ID=your_project_id \
  --dart-define=FIREBASE_AUTH_DOMAIN=your_project.firebaseapp.com \
  --dart-define=FIREBASE_STORAGE_BUCKET=your_project.appspot.com
```

### 3. Verify All Automated Checks

```bash
flutter pub get
flutter analyze
flutter test
cd backend && python -m pytest -v
```

---

## Deployment Targets & Audit Status

| Target | Status | Notes |
| --- | --- | --- |
| **Web (`flutter build web`)** | Supported & Verified | Builds cleanly to `build/web`. |
| **Android (`flutter build apk --debug`)** | Supported & Verified | Builds cleanly to `build/app/outputs/flutter-apk/app-debug.apk` (with `file_picker: ^8.3.7` and AGP 8 `BuildConfig` enabled in `android/gradle.properties`). |
| **Windows / macOS / Linux / iOS** | Not built on current host | Missing local Visual Studio C++ / Xcode / Linux toolchain; `firebase_*` 2023 pins lack native Windows/Linux support. |
