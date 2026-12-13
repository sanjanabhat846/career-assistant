"""Role profiles and normalized technical skill catalog for Phase 5."""

from dataclasses import dataclass


@dataclass(frozen=True)
class ProjectSuggestionTemplate:
    title: str
    description: str
    target_skills: tuple[str, ...]
    estimated_scope: str


@dataclass(frozen=True)
class RoleProfile:
    name: str
    required_skills: tuple[str, ...]
    preferred_skills: tuple[str, ...]
    qualifications: tuple[str, ...]
    projects: tuple[ProjectSuggestionTemplate, ...]


# Canonical skill name -> lowercase search aliases
SKILL_ALIASES: dict[str, tuple[str, ...]] = {
    "Python": ("python",),
    "Java": ("java",),
    "Dart": ("dart",),
    "Flutter": ("flutter",),
    "SQL": ("sql", "mysql", "postgresql", "postgres", "sqlite"),
    "FastAPI": ("fastapi",),
    "REST API": ("rest api", "restful api", "rest apis", "api", "apis"),
    "Machine Learning": ("machine learning", "ml"),
    "Deep Learning": ("deep learning", "neural network", "neural networks"),
    "PyTorch": ("pytorch", "torch"),
    "TensorFlow": ("tensorflow", "keras"),
    "Scikit-Learn": ("scikit-learn", "sklearn"),
    "LLM & Prompt Engineering": ("llm", "llms", "large language model", "prompt engineering", "openai", "gemini"),
    "RAG": ("rag", "retrieval augmented generation", "vector database", "chromadb", "pinecone", "faiss"),
    "NLP": ("nlp", "natural language processing", "spacy", "hugging face", "transformers"),
    "Computer Vision": ("computer vision", "opencv", "yolo", "cnn"),
    "Pandas": ("pandas",),
    "NumPy": ("numpy",),
    "Data Visualization": ("matplotlib", "seaborn", "plotly", "data visualization", "charts"),
    "Tableau": ("tableau",),
    "Power BI": ("power bi", "powerbi"),
    "Excel": ("excel", "spreadsheets"),
    "Statistics": ("statistics", "statistical", "hypothesis testing", "probability", "a/b testing"),
    "Feature Engineering": ("feature engineering", "data preprocessing", "data cleaning"),
    "MLOps": ("mlops", "mlflow", "model deployment", "model serving"),
    "Docker": ("docker", "containers", "containerization"),
    "Kubernetes": ("kubernetes", "k8s"),
    "Git": ("git", "github", "gitlab"),
    "CI/CD": ("ci/cd", "github actions", "jenkins", "continuous integration"),
    "Cloud (AWS/GCP/Azure)": ("aws", "gcp", "google cloud", "azure", "cloud"),
    "Firebase": ("firebase", "firestore", "firebase auth"),
    "State Management": ("provider", "riverpod", "bloc", "state management"),
    "Testing": ("unit test", "unit testing", "widget test", "pytest", "automated testing", "testing"),
    "Data Structures & Algorithms": ("data structures", "algorithms", "dsa"),
    "System Design": ("system design", "microservices", "distributed systems", "architecture"),
    "React": ("react", "reactjs"),
    "Node.js": ("node.js", "nodejs", "node"),
    "MongoDB": ("mongodb", "nosql"),
    "HTML/CSS": ("html", "css"),
    "Jupyter": ("jupyter", "notebook"),
}


ROLE_PROFILES: dict[str, RoleProfile] = {
    "AI Engineer": RoleProfile(
        name="AI Engineer",
        required_skills=(
            "Python",
            "LLM & Prompt Engineering",
            "RAG",
            "FastAPI",
            "REST API",
            "Docker",
            "Git",
        ),
        preferred_skills=("PyTorch", "Testing", "Cloud (AWS/GCP/Azure)"),
        qualifications=(
            "Bachelor's degree in Computer Science, AI, or related technical field",
            "Hands-on experience integrating LLM APIs and retrieval pipelines",
        ),
        projects=(
            ProjectSuggestionTemplate(
                title="Document Q&A Copilot with RAG & FastAPI",
                description=(
                    "Build a PDF ingestion + vector search service using Python, FastAPI, "
                    "and structured LLM citations with automated pytest coverage."
                ),
                target_skills=("Python", "LLM & Prompt Engineering", "RAG", "FastAPI", "Docker"),
                estimated_scope="2-3 weeks",
            ),
            ProjectSuggestionTemplate(
                title="LLM Evaluation & Guardrail Harness",
                description=(
                    "Create an automated benchmark suite validating JSON schema compliance, "
                    "hallucination checks, and latency across swappable LLM providers."
                ),
                target_skills=("Python", "LLM & Prompt Engineering", "REST API", "Testing"),
                estimated_scope="1-2 weeks",
            ),
        ),
    ),
    "Machine Learning Engineer": RoleProfile(
        name="Machine Learning Engineer",
        required_skills=(
            "Python",
            "Machine Learning",
            "Scikit-Learn",
            "PyTorch",
            "SQL",
            "Docker",
            "MLOps",
        ),
        preferred_skills=("TensorFlow", "FastAPI", "CI/CD"),
        qualifications=(
            "Bachelor's or Master's degree in Computer Science or Engineering",
            "Experience training, evaluating, and deploying ML models in production",
        ),
        projects=(
            ProjectSuggestionTemplate(
                title="End-to-End Churn Prediction & Serving Pipeline",
                description=(
                    "Train a Scikit-Learn/PyTorch model with reproducible feature pipelines, "
                    "serve predictions via FastAPI, and containerize with Docker."
                ),
                target_skills=("Python", "Machine Learning", "Scikit-Learn", "MLOps", "Docker"),
                estimated_scope="2-3 weeks",
            ),
            ProjectSuggestionTemplate(
                title="Model Monitoring & Drift Dashboard",
                description=(
                    "Track prediction metrics in SQL and automate retraining workflows with CI/CD."
                ),
                target_skills=("Python", "SQL", "MLOps", "Testing", "CI/CD"),
                estimated_scope="2 weeks",
            ),
        ),
    ),
    "Data Analyst": RoleProfile(
        name="Data Analyst",
        required_skills=(
            "SQL",
            "Python",
            "Pandas",
            "Excel",
            "Data Visualization",
            "Tableau",
            "Statistics",
        ),
        preferred_skills=("Power BI", "NumPy", "Git"),
        qualifications=(
            "Bachelor's degree in Data Analytics, Statistics, CS, or Business",
            "Strong SQL querying, data cleaning, and dashboard storytelling skills",
        ),
        projects=(
            ProjectSuggestionTemplate(
                title="E-Commerce Funnel & Retention SQL + BI Dashboard",
                description=(
                    "Write cohort/retention SQL queries, clean event logs in Pandas, and publish "
                    "an interactive KPI dashboard in Tableau or Power BI."
                ),
                target_skills=("SQL", "Python", "Pandas", "Tableau", "Data Visualization"),
                estimated_scope="1-2 weeks",
            ),
            ProjectSuggestionTemplate(
                title="A/B Experimentation & Statistical Report",
                description=(
                    "Analyze conversion test data using hypothesis testing and present findings "
                    "with clear charts and executive takeaways."
                ),
                target_skills=("Statistics", "Python", "Excel", "Data Visualization"),
                estimated_scope="1 week",
            ),
        ),
    ),
    "Python Developer": RoleProfile(
        name="Python Developer",
        required_skills=(
            "Python",
            "FastAPI",
            "REST API",
            "SQL",
            "Git",
            "Testing",
            "Docker",
        ),
        preferred_skills=("MongoDB", "CI/CD", "Cloud (AWS/GCP/Azure)"),
        qualifications=(
            "Bachelor's degree in Computer Science or equivalent software experience",
            "Experience building tested backend services and relational database schemas",
        ),
        projects=(
            ProjectSuggestionTemplate(
                title="Multi-Tenant Task & Webhook API Service",
                description=(
                    "Build an async FastAPI + SQL service with Pydantic validation, Docker setup, "
                    "and pytest integration tests."
                ),
                target_skills=("Python", "FastAPI", "REST API", "SQL", "Testing", "Docker"),
                estimated_scope="2 weeks",
            ),
            ProjectSuggestionTemplate(
                title="CLI & Automated Data Sync Pipeline",
                description=(
                    "Create a modular Python package consuming third-party REST APIs with retries, "
                    "logging, and GitHub Actions CI."
                ),
                target_skills=("Python", "REST API", "Git", "Testing", "CI/CD"),
                estimated_scope="1-2 weeks",
            ),
        ),
    ),
    "Software Developer": RoleProfile(
        name="Software Developer",
        required_skills=(
            "Data Structures & Algorithms",
            "Git",
            "REST API",
            "SQL",
            "Testing",
            "System Design",
            "Docker",
        ),
        preferred_skills=("Python", "Java", "CI/CD"),
        qualifications=(
            "Bachelor's degree in Computer Science or related engineering discipline",
            "Solid foundation in algorithms, modular architecture, and automated testing",
        ),
        projects=(
            ProjectSuggestionTemplate(
                title="Scalable URL Shortener & Analytics Backend",
                description=(
                    "Design a clean REST API backed by SQL caching, rate limiting, unit/integration "
                    "tests, and containerized deployment."
                ),
                target_skills=("REST API", "SQL", "System Design", "Testing", "Docker", "Git"),
                estimated_scope="2 weeks",
            ),
            ProjectSuggestionTemplate(
                title="Full-Stack Issue Tracker with CI Pipeline",
                description=(
                    "Implement role-based CRUD workflows, automated test suites, and CI checks."
                ),
                target_skills=("Git", "Testing", "CI/CD", "REST API", "SQL"),
                estimated_scope="2-3 weeks",
            ),
        ),
    ),
    "Flutter Developer": RoleProfile(
        name="Flutter Developer",
        required_skills=(
            "Flutter",
            "Dart",
            "State Management",
            "REST API",
            "Firebase",
            "Git",
            "Testing",
        ),
        preferred_skills=("CI/CD", "SQL", "Docker"),
        qualifications=(
            "Bachelor's degree in Computer Science or mobile engineering experience",
            "Experience building responsive cross-platform Flutter UIs with clean state management",
        ),
        projects=(
            ProjectSuggestionTemplate(
                title="Offline-First Expense Tracker with Provider & Firebase",
                description=(
                    "Build a responsive mobile/web Flutter app with Provider/Riverpod state, "
                    "Firebase Auth + Firestore sync, and widget tests."
                ),
                target_skills=("Flutter", "Dart", "State Management", "Firebase", "Testing"),
                estimated_scope="2 weeks",
            ),
            ProjectSuggestionTemplate(
                title="REST API Job Board Client with Automated CI",
                description=(
                    "Consume paginated REST endpoints, implement search/filters, and add "
                    "flutter analyze + widget test CI workflows."
                ),
                target_skills=("Flutter", "Dart", "REST API", "Git", "Testing", "CI/CD"),
                estimated_scope="1-2 weeks",
            ),
        ),
    ),
    "Data Scientist": RoleProfile(
        name="Data Scientist",
        required_skills=(
            "Python",
            "Statistics",
            "Machine Learning",
            "Pandas",
            "NumPy",
            "Scikit-Learn",
            "SQL",
        ),
        preferred_skills=("Feature Engineering", "Data Visualization", "Deep Learning"),
        qualifications=(
            "Bachelor's or Master's degree in Data Science, Statistics, Math, or CS",
            "Experience with exploratory data analysis, predictive modeling, and statistical validation",
        ),
        projects=(
            ProjectSuggestionTemplate(
                title="Customer Lifetime Value & Segmentation Study",
                description=(
                    "Combine SQL extraction, Pandas feature engineering, and Scikit-Learn "
                    "clustering/regression with clear validation metrics."
                ),
                target_skills=("Python", "SQL", "Pandas", "Feature Engineering", "Scikit-Learn"),
                estimated_scope="2 weeks",
            ),
            ProjectSuggestionTemplate(
                title="Experimentation & Predictive Modeling Notebook Suite",
                description=(
                    "Build reproducible statistical tests and cross-validated models with "
                    "clear business interpretation."
                ),
                target_skills=("Statistics", "Machine Learning", "NumPy", "Data Visualization"),
                estimated_scope="1-2 weeks",
            ),
        ),
    ),
}


def list_role_names() -> list[str]:
    return list(ROLE_PROFILES.keys())
