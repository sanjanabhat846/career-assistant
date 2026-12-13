# Environment Variable Documentation

All secret keys belong strictly in backend environment variables (`backend/.env`, ignored by Git). The Flutter frontend only receives public client configuration (`ANALYZER_API_URL` and Firebase Web/App options) via `--dart-define` or generated `lib/firebase_options.dart`.

---

## 1. FastAPI Backend (`backend/.env`)

Template: [backend/.env.example](../backend/.env.example) · Loader: [backend/app/config.py](../backend/app/config.py)

| Variable | Default | Required | Description |
| --- | --- | --- | --- |
| `LLM_PROVIDER` | `openai` | Yes (for AI routes) | LLM provider adapter: `openai`, `gemini`, `anthropic`, or `openai_compatible`. |
| `LLM_API_KEY` | `""` | Yes (for AI routes) | Secret API key for the chosen LLM provider. Never commit or place in Flutter code. |
| `LLM_MODEL` | Provider-specific | No | Model identifier (`gpt-4o-mini`, `gemini-2.5-flash`, `claude-3-5-sonnet-latest`). |
| `LLM_BASE_URL` | `""` | No | Optional custom base URL (for `openai_compatible` or proxy endpoints). |
| `LLM_TIMEOUT_SECONDS` | `45` | No | HTTP timeout (minimum clamped to `5.0`s) for upstream LLM requests. |
| `ALLOWED_ORIGINS` | `*` | No | Comma-separated CORS origins allowed to call FastAPI. |
| `JOBS_API_PROVIDER` | `""` | No | Optional live jobs provider (`adzuna` or `jsearch`). Blank uses clearly labeled sample portals. |
| `JOBS_API_KEY` | `""` | Conditional | API key for Adzuna (`app_key`) or JSearch (`X-RapidAPI-Key`). |
| `JOBS_APP_ID` | `""` | Conditional | Adzuna Application ID (required when `JOBS_API_PROVIDER=adzuna`). |
| `JOBS_API_HOST` | `""` | No | RapidAPI host override for JSearch (defaults to `jsearch.p.rapidapi.com`). |
| `JOBS_COUNTRY` | `in` | No | Default Adzuna country code (`in`, `us`, `gb`, etc.). |
| `REQUIRE_AUTH` | `false` | Recommended (Prod) | When `true`, enforces `Authorization: Bearer <Firebase ID Token>` and `X-User-Id` match. |
| `FIREBASE_WEB_API_KEY` | `""` | Conditional | Firebase Web API key used to verify ID tokens via Google Identity Toolkit when `REQUIRE_AUTH=true`. |

---

## 2. Flutter Client (`--dart-define`)

Loaders: [lib/config/api_config.dart](../lib/config/api_config.dart) & [lib/config/firebase_config.dart](../lib/config/firebase_config.dart)

| Flag | Default | Required | Description |
| --- | --- | --- | --- |
| `ANALYZER_API_URL` | `http://localhost:8000` | No | FastAPI backend URL (use `http://10.0.2.2:8000` for Android Emulator). |
| `FIREBASE_API_KEY` | `""` | Web/No-native-config | Public Firebase project Web API key. |
| `FIREBASE_APP_ID` | `""` | Web/No-native-config | Firebase App ID (`1:...:web:...`). |
| `FIREBASE_MESSAGING_SENDER_ID` | `""` | Web/No-native-config | Firebase Cloud Messaging Sender ID. |
| `FIREBASE_PROJECT_ID` | `""` | Web/No-native-config | Firebase Project ID. |
| `FIREBASE_AUTH_DOMAIN` | `""` | Optional | Firebase Auth domain (`<project>.firebaseapp.com`). |
| `FIREBASE_STORAGE_BUCKET` | `""` | Optional | Firebase Storage bucket (`<project>.appspot.com`). |
| `FIREBASE_MEASUREMENT_ID` | `""` | Optional | Google Analytics Measurement ID (Web). |
| `FIREBASE_IOS_BUNDLE_ID` | `""` | Optional | Apple bundle ID override if initializing iOS via `--dart-define`. |
