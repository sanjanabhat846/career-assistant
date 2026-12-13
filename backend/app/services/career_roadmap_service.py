"""Personalized career roadmap service with verified learning resources."""

import re
from typing import Optional

from ..data.role_profiles import ROLE_PROFILES, SKILL_ALIASES, list_role_names
from ..models import (
    CareerRoadmapRequest,
    CareerRoadmapResponse,
    LearningResourceItem,
    RecommendedProject,
    RoadmapMilestone,
)

# Verified official documentation & learning resources mapped by canonical skill
_VERIFIED_RESOURCES: dict[str, LearningResourceItem] = {
    "Python": LearningResourceItem(
        title="Official Python Tutorial",
        provider="Python.org",
        url="https://docs.python.org/3/tutorial/",
        skill="Python",
    ),
    "Dart": LearningResourceItem(
        title="Dart Language Tour",
        provider="Dart.dev",
        url="https://dart.dev/language",
        skill="Dart",
    ),
    "Flutter": LearningResourceItem(
        title="Flutter Documentation & Codelabs",
        provider="Flutter.dev",
        url="https://docs.flutter.dev/get-started/codelab",
        skill="Flutter",
    ),
    "FastAPI": LearningResourceItem(
        title="FastAPI Official User Guide",
        provider="FastAPI",
        url="https://fastapi.tiangolo.com/tutorial/",
        skill="FastAPI",
    ),
    "REST API": LearningResourceItem(
        title="MDN HTTP & REST Overview",
        provider="MDN Web Docs",
        url="https://developer.mozilla.org/en-US/docs/Web/HTTP/Overview",
        skill="REST API",
    ),
    "SQL": LearningResourceItem(
        title="PostgreSQL SQL Tutorial",
        provider="PostgreSQL Docs",
        url="https://www.postgresql.org/docs/current/tutorial.html",
        skill="SQL",
    ),
    "Docker": LearningResourceItem(
        title="Docker Get Started Guide",
        provider="Docker Docs",
        url="https://docs.docker.com/get-started/",
        skill="Docker",
    ),
    "Git": LearningResourceItem(
        title="Pro Git Book & Reference",
        provider="Git-SCM",
        url="https://git-scm.com/doc",
        skill="Git",
    ),
    "PyTorch": LearningResourceItem(
        title="PyTorch Beginner Tutorials",
        provider="PyTorch",
        url="https://pytorch.org/tutorials/",
        skill="PyTorch",
    ),
    "Scikit-Learn": LearningResourceItem(
        title="Scikit-Learn User Guide",
        provider="Scikit-Learn",
        url="https://scikit-learn.org/stable/user_guide.html",
        skill="Scikit-Learn",
    ),
    "Machine Learning": LearningResourceItem(
        title="Google Machine Learning Crash Course",
        provider="Google Developers",
        url="https://developers.google.com/machine-learning/crash-course",
        skill="Machine Learning",
    ),
    "Pandas": LearningResourceItem(
        title="Pandas 10 Minutes & User Guide",
        provider="PyData",
        url="https://pandas.pydata.org/docs/user_guide/10min.html",
        skill="Pandas",
    ),
    "NumPy": LearningResourceItem(
        title="NumPy Quickstart",
        provider="NumPy",
        url="https://numpy.org/doc/stable/user/quickstart.html",
        skill="NumPy",
    ),
    "LLM & Prompt Engineering": LearningResourceItem(
        title="Prompt Engineering Guide",
        provider="Google AI for Developers",
        url="https://ai.google.dev/gemini-api/docs/prompting-intro",
        skill="LLM & Prompt Engineering",
    ),
    "RAG": LearningResourceItem(
        title="Embeddings & Retrieval Guide",
        provider="Google AI for Developers",
        url="https://ai.google.dev/gemini-api/docs/embeddings",
        skill="RAG",
    ),
    "Firebase": LearningResourceItem(
        title="Add Firebase to Your Flutter App",
        provider="Firebase Docs",
        url="https://firebase.google.com/docs/flutter/setup",
        skill="Firebase",
    ),
    "State Management": LearningResourceItem(
        title="Flutter State Management Guide",
        provider="Flutter.dev",
        url="https://docs.flutter.dev/data-and-backend/state-mgmt/intro",
        skill="State Management",
    ),
    "Testing": LearningResourceItem(
        title="Testing Flutter & Python Apps",
        provider="Flutter.dev",
        url="https://docs.flutter.dev/testing/overview",
        skill="Testing",
    ),
    "Statistics": LearningResourceItem(
        title="Khan Academy Statistics & Probability",
        provider="Khan Academy",
        url="https://www.khanacademy.org/math/statistics-probability",
        skill="Statistics",
    ),
    "Tableau": LearningResourceItem(
        title="Tableau Free Training Videos",
        provider="Tableau",
        url="https://www.tableau.com/learn/training",
        skill="Tableau",
    ),
    "Data Visualization": LearningResourceItem(
        title="Matplotlib Tutorials",
        provider="Matplotlib",
        url="https://matplotlib.org/stable/tutorials/index.html",
        skill="Data Visualization",
    ),
    "Excel": LearningResourceItem(
        title="Excel Help & Learning",
        provider="Microsoft Support",
        url="https://support.microsoft.com/en-us/excel",
        skill="Excel",
    ),
    "MLOps": LearningResourceItem(
        title="MLOps Continuous Delivery Guide",
        provider="Google Cloud Architecture",
        url="https://cloud.google.com/architecture/mlops-continuous-delivery-and-automation-pipelines-in-machine-learning",
        skill="MLOps",
    ),
    "Data Structures & Algorithms": LearningResourceItem(
        title="Open Data Structures Textbook",
        provider="OpenDataStructures",
        url="https://opendatastructures.org/",
        skill="Data Structures & Algorithms",
    ),
    "System Design": LearningResourceItem(
        title="Cloud Architecture Center",
        provider="Google Cloud",
        url="https://cloud.google.com/architecture",
        skill="System Design",
    ),
}


def _resources_for_skills(skills: list[str]) -> list[LearningResourceItem]:
    items: list[LearningResourceItem] = []
    for skill in skills:
        resource = _VERIFIED_RESOURCES.get(skill)
        if resource is not None:
            items.append(resource)
    return items


class CareerRoadmapService:
    """Generates structured career roadmaps with gap analysis and verified resources."""

    def build_roadmap(self, request: CareerRoadmapRequest) -> CareerRoadmapResponse:
        target = request.target_career.strip()
        profile = next(
            (p for name, p in ROLE_PROFILES.items() if name.lower() == target.lower()),
            None,
        )
        if profile is None:
            profile = ROLE_PROFILES["Software Developer"]

        combined_text = (
            " ".join(request.resume_skills) + "\n" + (request.resume_text or "")
        ).lower()
        explicit_skills = {s.strip().lower() for s in request.resume_skills if s.strip()}

        all_role_skills = list(profile.required_skills) + [
            s for s in profile.preferred_skills if s not in profile.required_skills
        ]
        covered: list[str] = []
        missing: list[str] = []

        for skill in all_role_skills:
            aliases = SKILL_ALIASES.get(skill, (skill.lower(),))
            found = skill.lower() in explicit_skills or any(
                bool(re.search(rf"(?<![a-z0-9]){re.escape(a.lower())}(?![a-z0-9])", combined_text))
                for a in aliases
            )
            if found:
                covered.append(skill)
            else:
                missing.append(skill)

        slug = profile.name.lower().replace(" ", "_")
        req = list(profile.required_skills)
        stage1_skills = req[:2]
        stage2_skills = req[2:5]
        stage3_skills = req[5:] + [
            s for s in profile.preferred_skills[:2] if s not in req
        ]

        milestones = [
            RoadmapMilestone(
                id=f"{slug}_m1",
                stage="Stage 1: Foundations",
                title=f"Master Core Prerequisites for {profile.name}",
                description=(
                    f"Build fluency in {', '.join(stage1_skills)} and verify your "
                    "understanding with small hands-on exercises."
                ),
                skills_covered=stage1_skills,
                estimated_duration="2-3 weeks",
                resources=_resources_for_skills(stage1_skills),
            ),
            RoadmapMilestone(
                id=f"{slug}_m2",
                stage="Stage 2: Core Engineering Stack",
                title=f"Apply {', '.join(stage2_skills[:2])} in Real Workflows",
                description=(
                    f"Develop working modules using {', '.join(stage2_skills)} "
                    "and document your architecture choices."
                ),
                skills_covered=stage2_skills,
                estimated_duration="3-4 weeks",
                resources=_resources_for_skills(stage2_skills),
            ),
            RoadmapMilestone(
                id=f"{slug}_m3",
                stage="Stage 3: Testing, Tooling & Deployment",
                title="Production Readiness & Best Practices",
                description=(
                    f"Strengthen {', '.join(stage3_skills)} with automated tests, "
                    "version control workflows, and reproducible packaging."
                ),
                skills_covered=stage3_skills,
                estimated_duration="2-3 weeks",
                resources=_resources_for_skills(stage3_skills),
            ),
            RoadmapMilestone(
                id=f"{slug}_m4",
                stage="Stage 4: Portfolio & Role Readiness",
                title=f"Ship Capstone Project for {profile.name}",
                description=(
                    "Complete one end-to-end portfolio project targeting your missing "
                    "skills, publish clean documentation, and update your resume with "
                    "accurate, verified outcomes."
                ),
                skills_covered=missing[:4] if missing else req[:3],
                estimated_duration="2-3 weeks",
                resources=_resources_for_skills(missing[:3] if missing else req[:2]),
            ),
        ]

        projects = [
            RecommendedProject(
                title=p.title,
                description=p.description,
                target_skills=list(p.target_skills),
                estimated_scope=p.estimated_scope,
            )
            for p in profile.projects
        ]

        return CareerRoadmapResponse(
            target_career=profile.name,
            available_careers=list_role_names(),
            missing_technical_skills=missing,
            covered_skills=covered,
            milestones=milestones,
            recommended_projects=projects,
        )
