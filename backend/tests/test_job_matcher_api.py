"""Tests for Phase 5 Job Description Matching and Skill Gap Analysis."""

from fastapi.testclient import TestClient

from app.main import create_app


def test_roles_endpoint_lists_all_seven_supported_roles() -> None:
    app = create_app()
    client = TestClient(app)

    resp = client.get("/api/v1/roles")
    assert resp.status_code == 200
    roles = resp.json()["roles"]
    assert roles == [
        "AI Engineer",
        "Machine Learning Engineer",
        "Data Analyst",
        "Python Developer",
        "Software Developer",
        "Flutter Developer",
        "Data Scientist",
    ]


def test_job_match_distinguishes_applied_vs_mention_only_skills_and_explains_score() -> None:
    app = create_app()
    client = TestClient(app)

    # Python & FastAPI & REST API have applied project/work evidence.
    # Docker is ONLY listed in Skills without project/experience proof -> must be 'partial' (0.5 credit), NOT mastered!
    # RAG, LLM & Prompt Engineering, Git are missing -> 0.0 credit.
    resume_text = """
Aarav Mehta
aarav@example.com

Education
B.Tech in Computer Science

Skills
Python, FastAPI, REST API, Docker

Projects
- Built REST API microservice using Python and FastAPI for resume scoring.
"""

    resp = client.post(
        "/api/v1/job-match",
        json={
            "resume_text": resume_text,
            "target_role": "AI Engineer",
        },
    )
    assert resp.status_code == 200
    data = resp.json()

    matched_names = [item["skill"] for item in data["matching_skills"]]
    partial_names = [item["skill"] for item in data["partially_demonstrated_skills"]]
    missing_names = [item["skill"] for item in data["missing_skills"]]

    assert set(matched_names) == {"Python", "FastAPI", "REST API"}
    assert partial_names == ["Docker"]
    assert set(missing_names) == {"LLM & Prompt Engineering", "RAG", "Git"}

    # Verify transparent scoring math:
    # 3 matched (3.0) + 1 partial (0.5) = 3.5 / 7 = 50% skills score
    # Qualifications: 1 degree met (1.0) + 1 experience/LLM requirement partial/missing
    explanation = data["scoring_explanation"]
    assert explanation["matched_credit"] == 3.0
    assert explanation["partial_credit"] == 0.5
    assert explanation["total_required_skills"] == 7
    assert explanation["skills_score"] == 50
    expected_compat = round(
        explanation["skills_weight"] * explanation["skills_score"]
        + explanation["qualifications_weight"] * explanation["qualifications_score"]
    )
    assert data["compatibility_score"] == expected_compat
    assert len(data["recommended_skills_to_learn"]) >= 3
    assert len(data["recommended_projects"]) >= 1


def test_job_match_extracts_jd_skills_and_qualifications() -> None:
    app = create_app()
    client = TestClient(app)

    resp = client.post(
        "/api/v1/job-match",
        json={
            "resume_text": (
                "Priya Sharma\nEducation\nB.Tech Computer Science\n"
                "Experience\nDeveloped Flutter mobile apps using Dart, Firebase, and REST API.\n"
                "Wrote automated widget testing suites with Git."
            ),
            "target_role": "Flutter Developer",
            "job_description": (
                "Looking for a Flutter Developer with Bachelor's degree in Computer Science.\n"
                "Required: Flutter, Dart, State Management, REST API, Firebase, Git, Testing, Docker."
            ),
        },
    )
    assert resp.status_code == 200
    data = resp.json()

    assert "Docker" in data["extracted_required_skills"]
    assert "State Management" in data["extracted_required_skills"]
    assert any(
        "Bachelor" in q["requirement"] for q in data["extracted_qualifications"]
    )
    missing_names = [s["skill"] for s in data["missing_skills"]]
    assert "Docker" in missing_names
    assert "State Management" in missing_names


def test_job_match_requires_jd_or_target_role() -> None:
    app = create_app()
    client = TestClient(app)

    resp = client.post(
        "/api/v1/job-match",
        json={"resume_text": "Valid resume text with enough characters."},
    )
    assert resp.status_code == 422
