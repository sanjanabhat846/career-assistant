# Known Limitations & Platform Notes

1. **`flutter_localizations` Dependency Conflict with `syncfusion_flutter_pdf: 24.2.9`**
   - Flutter `3.32.8`'s SDK `flutter_localizations` pins `intl 0.20.2`, whereas `syncfusion_flutter_pdf: 24.2.9` requires `intl >=0.18.1 <0.20.0`.
   - **Resolution Implemented:** Kept `syncfusion_flutter_pdf: 24.2.9` intact and implemented `AppLocalizations` (`en`, `hi`, `es`) plus fallback Material/Widgets/Cupertino localization delegates in `lib/l10n/app_localizations.dart`. Full RTL / locale-specific Material widget translations beyond English fallback require aligning `syncfusion_flutter_pdf` with `intl 0.20.x`.

2. **Desktop & Apple Platform Build Constraints**
   - Pinned Firebase packages (`firebase_core: 2.15.1`, `firebase_auth: 4.9.0`, `cloud_firestore: 4.9.1`, `firebase_storage: 11.2.6`) support Android, iOS, macOS, and Web, and do **not** provide native Windows or Linux implementations (`FirebaseBootstrap` handles unconfigured desktop gracefully).
   - Native Windows desktop (`Visual Studio - develop Windows apps` not installed), iOS, macOS, and Linux builds could not be compiled on the current Windows audit host.

3. **Android NDK Version Warning**
   - `android/app/build.gradle.kts` uses `flutter.ndkVersion` (resolved to `26.3.11579264`), while Firebase plugins and `file_picker` declare NDK `27.0.12077973`. `flutter build apk --debug` succeeded cleanly (`app-debug.apk` built); bumping `ndkVersion = "27.0.12077973"` is optional if NDK `27` is installed.

4. **Scanned / Image-Only PDFs**
   - Optical Character Recognition (OCR) is not included. Scanned PDFs with fewer than 15 readable non-whitespace alphanumeric characters are rejected by `PdfExtractionService` with an explicit OCR-required error message.

5. **External Services Not Live-Invoked Without Credentials**
   - Automated tests verify FastAPI (`TestClient`) and Flutter HTTP/Firebase layers with injected mock LLM providers, `MockClient`, and in-memory Firebase fakes. Live external LLM calls (`OpenAI`/`Gemini`/`Anthropic`), live job APIs (`Adzuna`/`JSearch`), and live cloud writes require supplying your own credentials in `backend/.env` and Firebase project config.
