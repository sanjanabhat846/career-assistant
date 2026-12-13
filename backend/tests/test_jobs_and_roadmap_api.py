"""Tests for Phase 7 Job Recommendations and Personalized Career Roadmap."""

from fastapi.testclient import TestClient

from app.config import Settings
from app.main import create_app


def _default_settings() -> Settings:
    return Settings(
        llm_provider="openai",
        llm_api_key="",
        llm_model="gpt-4o-mini",
        llm_base_url="",
        llm_timeout_seconds=30.0,
        allowed_origins=["*"],
    )


def test_job_recommendations_marks_sample_listings_clearly_and_scores_compatibility() -> None:
    app = create_app(settings_loader=_default_settings)
    client = TestClient(app)

    resp = client.post(
        "/api/v1/job-recommendations",
        json={
            "resume_skills": ["Flutter", "Dart", "REST API", "Git"],
            "role": "Flutter",
            "experience_level": "entry",
        },
    )
    assert resp.status_code == 200
    data = resp.json()

    assert data["using_sample_data"] is True
    assert "sample reference listings" in data["data_notice"].lower()
    assert len(data["jobs"]) == 1

    job = data["jobs"][0]
    assert job["is_sample"] is True
    assert "Flutter" in job["title"]
    assert job["compatibility_percentage"] == 67  # 4 of 6 required skills
    assert job["apply_url"].startswith("https://")
    assert set(job["missing_skills"]) == {"State Management", "Testing"}


def test_job_recommendations_filters_by_location_and_experience() -> None:
    app = create_app(settings_loader=_default_settings)
    client = TestClient(app)

    resp = client.post(
        "/api/v1/job-recommendations",
        json={
            "resume_skills": ["Python", "SQL"],
            "location": "India",
            "experience_level": "entry",
        },
    )
    assert resp.status_code == 200
    jobs = resp.json()["jobs"]
    assert len(jobs) >= 2
    assert all("india" in j["location"].lower() for j in jobs)
    assert all(j["experience_bucket"] == "entry" for j in jobs)


def test_career_roadmap_generates_milestones_missing_skills_and_verified_resources() -> None:
    app = create_app(settings_loader=_default_settings)
    client = TestClient(app)

    resp = client.post(
        "/api/v1/career-roadmap",
        json={
            "target_career": "AI Engineer",
            "resume_skills": ["Python", "Git"],
        },
    )
    assert resp.status_code == 200
    data = resp.json()

    assert data["target_career"] == "AI Engineer"
    assert "Python" in data["covered_skills"]
    assert "Git" in data["covered_skills"]
    assert "RAG" in data["missing_technical_skills"]
    assert "FastAPI" in data["missing_technical_skills"]
    assert len(data["milestones"]) == 4
    assert all(m["id"].startswith("ai_engineer_m") for m in data["milestones"])
    assert any(len(m["resources"]) > 0 for m in data["milestones"])
    assert len(data["recommended_projects"]) >= 1
