# Backend API Documentation

Base URL (default local development): `http://localhost:8000`  
Defined in [backend/app/main.py](../backend/app/main.py) and [backend/app/models.py](../backend/app/models.py).

---

## Authentication & Ownership Headers

When `REQUIRE_AUTH=true` in `backend/.env`, all `/api/v1/*` analysis endpoints (except `GET /health` and `GET /api/v1/roles`) require:

| Header | Required | Description |
| --- | --- | --- |
| `Authorization` | Yes (when `REQUIRE_AUTH=true`) | `Bearer <Firebase ID Token>` verified via Google Identity Toolkit (`FIREBASE_WEB_API_KEY`). |
| `X-User-Id` | Optional (enforced if sent) | Must match the authenticated Firebase token `uid`; mismatch returns `403 ownership_mismatch`. |

The Flutter client automatically attaches both headers when signed in via `AuthProvider` and `BackendAnalyzerService` (`lib/services/backend_client_resolver.dart`).

---

## Standard Error Responses

| HTTP Status | Error `code` | Cause |
| --- | --- | --- |
| `401` | `authentication_required` / `invalid_token` / `invalid_authorization_header` | Missing, malformed, or expired Bearer token when `REQUIRE_AUTH=true`. |
| `403` | `ownership_mismatch` | Token `uid` does not match `X-User-Id` or `{user_id}` path parameter. |
| `422` | *(FastAPI ValidationError)* | Request body violates schema constraints (e.g., `resume_text` < 20 chars). |
| `502` | `llm_upstream_error` / `llm_invalid_response` | Upstream LLM API failed or returned invalid JSON/schema. |
| `503` | `llm_not_configured` / `auth_verifier_not_configured` | Required `LLM_API_KEY` or `FIREBASE_WEB_API_KEY` missing in `backend/.env`. |

---

## Endpoints

### 1. Health Check
- **Method & Path:** `GET /health`
- **Auth:** None
- **Response (`HealthResponse`):**
  ```json
  {
    "status": "ok",
    "llm_configured": false,
    "provider": "openai",
    "model": "gpt-4o-mini"
  }
  ```

### 2. Ownership Verification Check
- **Method & Path:** `GET /api/v1/users/{user_id}/access-check`
- **Auth:** Always required (`Bearer <token>`)
- **Response (`200`):** `{"authorized": true, "uid": "<user_id>"}`

### 3. Supported Career Roles
- **Method & Path:** `GET /api/v1/roles`
- **Auth:** None
- **Response (`200`):** Returns the 7 supported roles (`AI Engineer`, `Machine Learning Engineer`, `Data Analyst`, `Python Developer`, `Software Developer`, `Flutter Developer`, `Data Scientist`) along with each role's `required_skills`, `preferred_skills`, and `qualifications`.

### 4. AI Resume & ATS Analysis
- **Method & Path:** `POST /api/v1/analyze-resume`
- **Auth:** Optional (`REQUIRE_AUTH`)
- **Request (`AnalyzeResumeRequest`):**
  - `resume_text` (`string`, 20–60,000 non-whitespace chars, required)
  - `file_name` (`string?`, default `"Resume.pdf"`)
  - `job_description` (`string?`, max 15,000 chars)
  - `parsed_resume` (`ParsedResumeInput?`: `name`, `email`, `phone`, `education`, `skills`, `projects`, `experience`, `internships`, `certifications`)
- **Response (`ResumeAnalysisResponse`):**
  - `overall_score` (`0..100`), `ats_score` (`0..100`)
  - `ats_breakdown`: `section_completeness`, `keyword_relevance`, `job_description_alignment`, `readability`, `formatting_compatibility`, `skills_relevance`
  - `section_feedback`: `education`, `skills`, `experience`, `projects`, `certifications`
  - `strengths`, `weaknesses`, `missing_sections`, `grammar_and_writing_suggestions`, `formatting_and_readability_issues`, `actionable_suggestions`, `matched_keywords`, `missing_keywords`
  - `provider`, `model`, `disclaimer`

### 5. Job Description & Skill-Gap Matching
- **Method & Path:** `POST /api/v1/job-match`
- **Auth:** Optional (`REQUIRE_AUTH`)
- **Request (`JobMatchRequest`):**
  - `resume_text` (`string`, 20–60,000 chars, required)
  - `job_description` (`string?`, max 20,000 chars)
  - `target_role` (`string?`, max 120 chars)
  - `parsed_resume` (`ParsedResumeInput?`)
  - *Constraint:* At least one of `job_description` or `target_role` must be non-empty.
- **Response (`JobMatchResponse`):**
  - `compatibility_score` (`0..100`), `target_role`, `available_roles`
  - `extracted_required_skills`, `extracted_qualifications` (`met` | `partial` | `missing`)
  - `matching_skills` (applied evidence, credit `1.0`), `partially_demonstrated_skills` (mention-only, credit `0.5`), `missing_skills` (credit `0.0`)
  - `recommended_skills_to_learn`, `recommended_projects`
  - `scoring_explanation` (`formula`, `skills_score`, `qualifications_score`, weights, credits, notes)

### 6. AI Resume Improvement
- **Method & Path:** `POST /api/v1/improve-resume`
- **Auth:** Optional (`REQUIRE_AUTH`)
- **Request (`ImproveResumeRequest`):**
  - `resume_text` (`string`, 20–60,000 chars, required)
  - `target_role`, `professional_summary`, `job_description`, `parsed_resume` (all optional)
- **Response (`ResumeImproveResponse`):**
  - `target_role`, `improved_summary`, `suggestions` (`id`, `category`, `title`, `original_text`, `improved_text`, `reason`, `action_verbs_suggested`, `factual_preservation_note`), `grammar_and_readability_notes`, `role_specific_tips`, `provider`, `model`, `disclaimer`

### 7. Job Recommendations
- **Method & Path:** `POST /api/v1/job-recommendations`
- **Auth:** Optional (`REQUIRE_AUTH`)
- **Request (`JobRecommendationsRequest`):**
  - `resume_skills` (`list[str]`), `resume_text` (`string?`), `role` (`string?`), `location` (`string?`), `experience_level` (`"all" | "entry" | "mid" | "senior"`), `preferred_country` (`string?`)
- **Response (`JobRecommendationsResponse`):**
  - `jobs` (each with `title`, `company`, `location`, `experience_level`, `required_skills`, `compatibility_percentage`, `matched_skills`, `missing_skills`, `apply_url`, `is_sample`, `source`), `using_sample_data`, `data_notice`, `applied_filters`

### 8. Career Learning Roadmap
- **Method & Path:** `POST /api/v1/career-roadmap`
- **Auth:** Optional (`REQUIRE_AUTH`)
- **Request (`CareerRoadmapRequest`):** `target_career` (required), `resume_skills`, `resume_text`
- **Response (`CareerRoadmapResponse`):** `target_career`, `available_careers`, `missing_technical_skills`, `covered_skills`, `milestones` (stages 1–4 with verified learning resources), `recommended_projects`

### 9. Interview Preparation (Generate & Evaluate)
- **Method & Path:** `POST /api/v1/interview/generate`
  - **Request (`GenerateInterviewRequest`):** `resume_text` (required), `target_role` (required), `parsed_resume`, `question_count_per_section` (`2..6`, default `3`)
  - **Response (`GenerateInterviewResponse`):** `target_role`, `technical_questions` (includes MCQs with `options` & `correct_option_index`), `project_questions`, `hr_questions`, `provider`, `model`, `disclaimer`
- **Method & Path:** `POST /api/v1/interview/evaluate`
  - **Request (`EvaluateInterviewAnswerRequest`):** `question`, `category` (`technical|project|hr`), `question_type` (`open_ended|mcq`), `user_answer`, `target_role?`, `resume_context?`, `options?`, `correct_option_index?`, `selected_option_index?`
  - **Response (`EvaluateInterviewAnswerResponse`):** `score` (`0..100`), `is_correct`, `feedback`, `strengths`, `improvement_suggestions`, `sample_strong_points`, `provider`, `model`, `disclaimer`
