# Feature Documentation

## 1. Navigation, Themes, Localization & Accessibility
- **Responsive Navigation Shell (`MainShellScreen`)**: Uses `NavigationRail` on desktop/wide viewports (`>= 1024px`) and `NavigationBar` on mobile/tablet across 5 primary tabs: **Home**, **Resume Analysis**, **Career**, **Profile**, and **Settings**. Includes `PopScope` back-button handling (secondary tabs return to **Home**; **Home** prompts `"Press back again to exit"`).
- **Light & Dark Material 3 Themes (`AppTheme`)**: Consistent typography, `48x48` minimum touch targets, `NavigationRailThemeData`, `ChipThemeData`, `DialogThemeData`, `SnackBarThemeData`, and accessible contrast.
- **Localization (`AppLocalizations` + `LocaleProvider`)**: Supports runtime language switching among **English (`en`)**, **हिन्दी (`hi`)**, and **Español (`es`)** without external `intl` SDK pin conflicts.
- **Accessibility & Motion (`ThemeProvider`)**: Supports Text Size scaling presets (`1.0x`, `1.15x`, `1.3x`, clamped `0.85x–2.0x` globally) and `Reduce Motion` (switches transitions to `Duration.zero` and sets `MediaQueryData.disableAnimations`).

## 2. PDF Resume Upload, Validation & Structured Parsing
- **Validation (`PdfExtractionService`)**: Validates `.pdf` extension, non-empty bytes, and maximum 10 MB size; handles corrupted/encrypted PDFs cleanly.
- **Multi-Page Text Extraction (`syncfusion_flutter_pdf`)**: Extracts text across all PDF pages and detects image-only / scanned PDFs with an explicit OCR-required message.
- **Structured Parsing & Inline Editing (`ResumeParserService` & `UploadScreen`)**: Parses Contact (`name`, `email`, `phone`), `education`, `skills`, `projects`, `experience`, `internships`, and `certifications`, renders an organized preview, and lets users edit all fields before analysis.

## 3. AI Resume Analyzer & ATS Compatibility Checker
- **Grounded Scoring (`POST /api/v1/analyze-resume`)**: Combines deterministic pre-checks (`ats_heuristics.py`) with external LLM evaluation (`openai`, `gemini`, `anthropic`, `openai_compatible`).
- **Comprehensive Breakdown (`ResultScreen`)**: Displays overall score (`0–100`), ATS compatibility score (`0–100`), 6 ATS sub-scores (section completeness, keyword relevance, JD alignment, readability, formatting compatibility, skills relevance), section-by-section feedback, strengths, weaknesses, missing sections, grammar tips, readability issues, actionable suggestions, matched/missing keywords, plus local `AIService` company compatibility matching.

## 4. Job Description Matching & Skill-Gap Analysis
- **Evidence-Weighted Matching (`JobMatcherService` & `JobMatchDashboard`)**: Distinguishes skills demonstrated in applied contexts (Projects, Experience, Internships, Certifications, action bullets = `1.0` credit) from mention-only skills (`0.5` credit) and missing skills (`0.0` credit).
- **7 Supported Career Roles (`GET /api/v1/roles`)**: `AI Engineer`, `Machine Learning Engineer`, `Data Analyst`, `Python Developer`, `Software Developer`, `Flutter Developer`, and `Data Scientist`, plus custom pasted job descriptions.
- **Visual Comparison Dashboard**: Shows compatibility formula math, qualification checks, matching/partial/missing skills, recommended skills to learn, and tailored portfolio project ideas.

## 5. AI Resume Improvement (Before & After)
- **Factual-Preserving Rewrites (`POST /api/v1/improve-resume`, `ResumeImproveScreen`)**: Improves professional summary, project bullets, experience, internships, action verbs, grammar, and role alignment without fabricating skills or metrics.
- **Interactive Diff Workflow**: Displays before-and-after comparison cards allowing accept/reject decisions per suggestion and saves accepted improvements into `StorageService` without altering the original uploaded resume.

## 6. Job Recommendations & Personalized Career Roadmap
- **Job Recommendations (`JobRecommendationsView`)**: Filters by role, location, and experience level (`entry`, `mid`, `senior`). Integrates with Adzuna or JSearch when configured, or falls back to clearly labeled sample reference listings pointing to official company career portals.
- **Career Roadmap (`CareerRoadmapView`)**: Computes missing technical skills for a selected target role, builds a 4-stage learning roadmap with verified official documentation links and portfolio projects, and persists milestone completion progress.

## 7. AI Interview Preparation
- **Sectioned Interview Practice (`InterviewPrepScreen`)**: Separate **Technical** (including MCQs with 4 options and correctness evaluation), **Project-Based**, and **HR** interview sections grounded in the candidate's resume, plus an interactive **Mock Interview** conversation view and **History** score log. Includes transparent disclaimer that AI evaluations are for practice only.

## 8. Professional Resume Builder & A4 PDF Export
- **Structured Editor & Live Preview (`ResumeBuilderScreen`, `ResumePreviewWidget`)**: Supports multiple named role-specific versions (never overwriting uploaded resumes), 3 visual templates (`Classic`, `Modern`, `Minimalist`), and interactive section reordering.
- **A4 PDF Generation & Download (`ResumePdfExporter`, `ResumeDownloader`)**: Exports formatted multi-page A4 (`595x842 pt`) PDFs preserving template design and user section order across Web (`Blob` download) and IO platforms.

## 9. Firebase Auth, Cloud Storage, History & Analytics
- **Authentication (`AuthGate`, `AuthService`, `AuthRepository`)**: Email/Password sign-up and login, email verification gate, password reset emails, and unconfigured-Firebase detection.
- **Cloud Persistence (`CloudResumeRepository`, `FirestoreCloudHistoryDataSource`, `FirebaseResumeBlobStorage`)**: Uploads original PDFs to Firebase Storage under `/users/{uid}/resumes/{resumeId}/{fileName}`, saves structured resume records, analysis reports, builder versions, and activity logs under `users/{uid}`, compares old vs. new analysis scores, shows progress analytics, and supports deleting resumes alongside linked reports.
