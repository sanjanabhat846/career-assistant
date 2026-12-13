# Career Assistant — AI Resume & ATS Analyzer Backend

A Python **FastAPI** backend that evaluates extracted resume text and optional target job descriptions using a configurable external LLM provider (`openai`, `gemini`, `anthropic`, or `openai_compatible`).

All external AI API keys live strictly in backend environment variables — never in Flutter client code.

---

## Setup Instructions

1. **Create and activate a virtual environment** (from `backend/`):

   ```bash
   cd backend
   python -m venv .venv
   # Windows PowerShell:
   .venv\Scripts\Activate.ps1
   # macOS / Linux:
   source .venv/bin/activate
   ```

2. **Install dependencies**:

   ```bash
   pip install -r requirements.txt
   ```

3. **Configure environment variables**:

   ```bash
   cp .env.example .env
   ```

   Edit `.env` and set your provider, API key, and model:
   - `LLM_PROVIDER`: `openai` | `gemini` | `anthropic` | `openai_compatible`
   - `LLM_API_KEY`: your secret API key
   - `LLM_MODEL`: e.g. `gpt-4o-mini`, `gemini-2.5-flash`, or `claude-3-5-sonnet-latest`

4. **Run the FastAPI server**:

   ```bash
   uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
   ```

   Open `http://127.0.0.1:8000/health` or `http://localhost:8000/docs` in your browser.
   *(Note: If you bind `--host 0.0.0.0`, still visit `http://localhost:8000` or `http://127.0.0.1:8000` in your browser — Windows browsers reject `http://0.0.0.0:8000` with `ERR_ADDRESS_INVALID`.)*

5. **Run backend tests**:

   ```bash
   pytest
   ```

---

## Connect Flutter Frontend

By default, Flutter targets `http://localhost:8000`. Override at run/build time if needed (for example, Android Emulator uses `http://10.0.2.2:8000`):

```bash
flutter run --dart-define=ANALYZER_API_URL=http://10.0.2.2:8000
```

---

## Endpoints

- `GET /health` — Reports backend status, whether `LLM_API_KEY` is configured, and active provider/model (without exposing secrets).
- `POST /api/v1/analyze-resume` — Accepts extracted resume text, optional parsed sections, and optional job description; returns strictly validated JSON with overall score (0–100), ATS score & 6-dimension breakdown, section feedback, strengths, weaknesses, missing sections, grammar/writing suggestions, formatting/readability issues, and actionable suggestions.
  - Returns HTTP `503` (`llm_not_configured`) if `LLM_API_KEY` is missing (never fabricates fake AI results).
- `GET /api/v1/roles` — Lists the 7 supported target roles (`AI Engineer`, `Machine Learning Engineer`, `Data Analyst`, `Python Developer`, `Software Developer`, `Flutter Developer`, `Data Scientist`) and their skill/qualification profiles.
- `POST /api/v1/job-match` — Compares extracted resume evidence against a pasted job description and/or target role, distinguishing applied skills (`1.0` credit) from mention-only skills (`0.5` credit) and missing skills (`0.0` credit), returning transparent score math, qualifications checks, skills to learn, and recommended portfolio projects.
- `POST /api/v1/improve-resume` — Generates factual-preserving before-and-after rewrite suggestions (summary, projects, experience, internships, action verbs, grammar, role-specific tips) via the configured external LLM provider (`503` if `LLM_API_KEY` is missing).
- `POST /api/v1/job-recommendations` — Recommends jobs using a configured external job API (`JOBS_API_PROVIDER=adzuna|jsearch`) or returns clearly labeled sample reference listings pointing to official company career portals.
- `POST /api/v1/career-roadmap` — Generates a 4-stage learning roadmap with missing technical skills, verified learning resources, and practical portfolio projects.
- `POST /api/v1/interview/generate` — Generates separate Technical (including MCQs), Project-based, and HR interview questions grounded in the uploaded resume and target role (`503` if `LLM_API_KEY` is missing).
- `POST /api/v1/interview/evaluate` — Evaluates submitted open-ended or MCQ practice answers with feedback and improvement suggestions (`503` if `LLM_API_KEY` is missing).

---

## Optional Live Job Listing API Setup

Leave `JOBS_API_PROVIDER` blank to use clearly labeled sample career-portal references. To enable live job listings, set one of the following in `backend/.env`:

- **Adzuna:**
  - `JOBS_API_PROVIDER=adzuna`
  - `JOBS_APP_ID=your_adzuna_app_id`
  - `JOBS_API_KEY=your_adzuna_api_key`
  - `JOBS_COUNTRY=in` (`in`, `us`, `gb`, etc.)
- **JSearch (RapidAPI):**
  - `JOBS_API_PROVIDER=jsearch`
  - `JOBS_API_KEY=your_rapidapi_key`
  - `JOBS_API_HOST=jsearch.p.rapidapi.com`
