import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/ai_resume_analysis.dart';
import '../models/career_roadmap.dart';
import '../models/interview_prep.dart';
import '../models/job_match_analysis.dart';
import '../models/job_recommendation.dart';
import '../models/parsed_resume.dart';
import '../models/resume_improvement.dart';

/// Exception thrown when communicating with the FastAPI AI analyzer backend.
class BackendAnalyzerException implements Exception {
  final int? statusCode;
  final String code;
  final String message;

  const BackendAnalyzerException({
    this.statusCode,
    required this.code,
    required this.message,
  });

  @override
  String toString() => message;
}

/// HTTP client communicating with the Python FastAPI AI & ATS analyzer backend.
class BackendAnalyzerService {
  final String baseUrl;
  final http.Client _client;
  final Duration timeout;
  final Future<String?> Function()? idTokenProvider;
  final String? Function()? userIdProvider;

  BackendAnalyzerService({
    String? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 45),
    this.idTokenProvider,
    this.userIdProvider,
  })  : baseUrl = (baseUrl ?? ApiConfig.analyzerBaseUrl)
            .replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client();

  Future<Map<String, String>> _buildHeaders() async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = idTokenProvider != null ? await idTokenProvider!() : null;
    final uid = userIdProvider != null ? userIdProvider!() : null;
    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }
    if (uid != null && uid.trim().isNotEmpty) {
      headers['X-User-Id'] = uid.trim();
    }
    return headers;
  }

  /// Sends extracted resume text and optional job description for AI + ATS analysis.
  Future<AiResumeAnalysis> analyzeResume({
    required String resumeText,
    String? fileName,
    String? jobDescription,
    ParsedResumeData? parsedResume,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/analyze-resume');
    final body = <String, dynamic>{
      'resume_text': resumeText,
      if (fileName != null && fileName.trim().isNotEmpty)
        'file_name': fileName.trim(),
      if (jobDescription != null && jobDescription.trim().isNotEmpty)
        'job_description': jobDescription.trim(),
      if (parsedResume != null)
        'parsed_resume': {
          'name': parsedResume.name,
          'email': parsedResume.email,
          'phone': parsedResume.phone,
          'education': parsedResume.education,
          'skills': parsedResume.skills,
          'projects': parsedResume.projects,
          'experience': parsedResume.experience,
          'internships': parsedResume.internships,
          'certifications': parsedResume.certifications,
        },
    };

    final http.Response response;
    try {
      final headers = await _buildHeaders();
      response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const BackendAnalyzerException(
        code: 'timeout',
        message:
            'AI analyzer backend timed out. Ensure the FastAPI server is responsive and try again.',
      );
    } catch (e) {
      throw BackendAnalyzerException(
        code: 'network_error',
        message:
            'Could not connect to the AI analyzer backend at $baseUrl. '
            'Start the FastAPI server (see backend/README.md) and retry.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Root JSON must be an object.');
      }
      decoded = raw;
    } catch (_) {
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: 'invalid_json',
        message:
            'Analyzer backend returned invalid JSON (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode >= 400) {
      final code = (decoded['code'] as String?) ?? 'backend_error';
      final detail = decoded['detail'];
      final message = detail is String && detail.trim().isNotEmpty
          ? detail
          : 'Backend returned HTTP ${response.statusCode}.';
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: code,
        message: message,
      );
    }

    try {
      return AiResumeAnalysis.fromJson(decoded);
    } on FormatException catch (e) {
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: 'schema_validation_error',
        message: 'Invalid analysis payload from backend: ${e.message}',
      );
    }
  }

  /// Matches resume text/sections against a job description and/or target role.
  Future<JobMatchAnalysis> matchJob({
    required String resumeText,
    String? jobDescription,
    String? targetRole,
    ParsedResumeData? parsedResume,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/job-match');
    final body = <String, dynamic>{
      'resume_text': resumeText,
      if (jobDescription != null && jobDescription.trim().isNotEmpty)
        'job_description': jobDescription.trim(),
      if (targetRole != null && targetRole.trim().isNotEmpty)
        'target_role': targetRole.trim(),
      if (parsedResume != null)
        'parsed_resume': {
          'name': parsedResume.name,
          'email': parsedResume.email,
          'phone': parsedResume.phone,
          'education': parsedResume.education,
          'skills': parsedResume.skills,
          'projects': parsedResume.projects,
          'experience': parsedResume.experience,
          'internships': parsedResume.internships,
          'certifications': parsedResume.certifications,
        },
    };

    final http.Response response;
    try {
      final headers = await _buildHeaders();
      response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const BackendAnalyzerException(
        code: 'timeout',
        message:
            'Job matcher backend timed out. Ensure the FastAPI server is running.',
      );
    } catch (_) {
      throw BackendAnalyzerException(
        code: 'network_error',
        message:
            'Could not connect to the backend at $baseUrl. '
            'Start the FastAPI server (see backend/README.md) and retry.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Root JSON must be an object.');
      }
      decoded = raw;
    } catch (_) {
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: 'invalid_json',
        message:
            'Backend returned invalid JSON (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode >= 400) {
      final code = (decoded['code'] as String?) ?? 'backend_error';
      final detail = decoded['detail'];
      final message = detail is String && detail.trim().isNotEmpty
          ? detail
          : 'Backend returned HTTP ${response.statusCode}.';
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: code,
        message: message,
      );
    }

    try {
      return JobMatchAnalysis.fromJson(decoded);
    } on FormatException catch (e) {
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: 'schema_validation_error',
        message: 'Invalid job match payload from backend: ${e.message}',
      );
    }
  }

  /// Generates factual-preserving before-and-after resume rewrite suggestions.
  Future<ResumeImprovementResult> improveResume({
    required String resumeText,
    String? targetRole,
    String? professionalSummary,
    String? jobDescription,
    ParsedResumeData? parsedResume,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/improve-resume');
    final body = <String, dynamic>{
      'resume_text': resumeText,
      if (targetRole != null && targetRole.trim().isNotEmpty)
        'target_role': targetRole.trim(),
      if (professionalSummary != null && professionalSummary.trim().isNotEmpty)
        'professional_summary': professionalSummary.trim(),
      if (jobDescription != null && jobDescription.trim().isNotEmpty)
        'job_description': jobDescription.trim(),
      if (parsedResume != null)
        'parsed_resume': {
          'name': parsedResume.name,
          'email': parsedResume.email,
          'phone': parsedResume.phone,
          'education': parsedResume.education,
          'skills': parsedResume.skills,
          'projects': parsedResume.projects,
          'experience': parsedResume.experience,
          'internships': parsedResume.internships,
          'certifications': parsedResume.certifications,
        },
    };

    final http.Response response;
    try {
      final headers = await _buildHeaders();
      response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const BackendAnalyzerException(
        code: 'timeout',
        message:
            'AI resume improver timed out. Ensure the FastAPI server is running.',
      );
    } catch (_) {
      throw BackendAnalyzerException(
        code: 'network_error',
        message:
            'Could not connect to the backend at $baseUrl. '
            'Start the FastAPI server (see backend/README.md) and retry.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Root JSON must be an object.');
      }
      decoded = raw;
    } catch (_) {
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: 'invalid_json',
        message:
            'Backend returned invalid JSON (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode >= 400) {
      final code = (decoded['code'] as String?) ?? 'backend_error';
      final detail = decoded['detail'];
      final message = detail is String && detail.trim().isNotEmpty
          ? detail
          : 'Backend returned HTTP ${response.statusCode}.';
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: code,
        message: message,
      );
    }

    try {
      return ResumeImprovementResult.fromJson(decoded);
    } on FormatException catch (e) {
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: 'schema_validation_error',
        message: 'Invalid improvement payload from backend: ${e.message}',
      );
    }
  }

  /// Fetches job recommendations based on resume skills, filters, and preferences.
  Future<JobRecommendationsResult> fetchJobRecommendations({
    List<String> resumeSkills = const [],
    String? resumeText,
    String? role,
    String? location,
    String experienceLevel = 'all',
    String? preferredCountry,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/job-recommendations');
    final body = <String, dynamic>{
      'resume_skills': resumeSkills,
      if (resumeText != null && resumeText.trim().isNotEmpty)
        'resume_text': resumeText.trim(),
      if (role != null && role.trim().isNotEmpty) 'role': role.trim(),
      if (location != null && location.trim().isNotEmpty)
        'location': location.trim(),
      'experience_level': experienceLevel,
      if (preferredCountry != null && preferredCountry.trim().isNotEmpty)
        'preferred_country': preferredCountry.trim(),
    };

    final decoded = await _postJson(uri, body);
    try {
      return JobRecommendationsResult.fromJson(decoded);
    } on FormatException catch (e) {
      throw BackendAnalyzerException(
        code: 'schema_validation_error',
        message: 'Invalid job recommendations payload: ${e.message}',
      );
    }
  }

  /// Generates a structured career roadmap with milestones and learning resources.
  Future<CareerRoadmapResult> fetchCareerRoadmap({
    required String targetCareer,
    List<String> resumeSkills = const [],
    String? resumeText,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/career-roadmap');
    final body = <String, dynamic>{
      'target_career': targetCareer.trim(),
      'resume_skills': resumeSkills,
      if (resumeText != null && resumeText.trim().isNotEmpty)
        'resume_text': resumeText.trim(),
    };

    final decoded = await _postJson(uri, body);
    try {
      return CareerRoadmapResult.fromJson(decoded);
    } on FormatException catch (e) {
      throw BackendAnalyzerException(
        code: 'schema_validation_error',
        message: 'Invalid career roadmap payload: ${e.message}',
      );
    }
  }

  /// Generates technical, project-based, and HR interview questions.
  Future<InterviewQuestionSet> generateInterviewQuestions({
    required String resumeText,
    required String targetRole,
    ParsedResumeData? parsedResume,
    int questionCountPerSection = 3,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/interview/generate');
    final body = <String, dynamic>{
      'resume_text': resumeText,
      'target_role': targetRole.trim(),
      'question_count_per_section': questionCountPerSection,
      if (parsedResume != null)
        'parsed_resume': {
          'name': parsedResume.name,
          'email': parsedResume.email,
          'phone': parsedResume.phone,
          'education': parsedResume.education,
          'skills': parsedResume.skills,
          'projects': parsedResume.projects,
          'experience': parsedResume.experience,
          'internships': parsedResume.internships,
          'certifications': parsedResume.certifications,
        },
    };

    final decoded = await _postJson(uri, body);
    try {
      return InterviewQuestionSet.fromJson(decoded);
    } on FormatException catch (e) {
      throw BackendAnalyzerException(
        code: 'schema_validation_error',
        message: 'Invalid interview questions payload: ${e.message}',
      );
    }
  }

  /// Evaluates a candidate's submitted practice interview answer via backend AI.
  Future<InterviewAnswerEvaluation> evaluateInterviewAnswer({
    required InterviewQuestionItem question,
    required String userAnswer,
    String? targetRole,
    String? resumeContext,
    int? selectedOptionIndex,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/interview/evaluate');
    final body = <String, dynamic>{
      'question': question.question,
      'category': question.category,
      'question_type': question.questionType,
      'user_answer': userAnswer.trim(),
      if (targetRole != null && targetRole.trim().isNotEmpty)
        'target_role': targetRole.trim(),
      if (resumeContext != null && resumeContext.trim().isNotEmpty)
        'resume_context': resumeContext.trim(),
      if (question.isMcq) 'options': question.options,
      if (question.correctOptionIndex != null)
        'correct_option_index': question.correctOptionIndex,
      if (selectedOptionIndex != null)
        'selected_option_index': selectedOptionIndex,
    };

    final decoded = await _postJson(uri, body);
    try {
      return InterviewAnswerEvaluation.fromJson(decoded);
    } on FormatException catch (e) {
      throw BackendAnalyzerException(
        code: 'schema_validation_error',
        message: 'Invalid interview evaluation payload: ${e.message}',
      );
    }
  }

  Future<Map<String, dynamic>> _postJson(
    Uri uri,
    Map<String, dynamic> body,
  ) async {
    final http.Response response;
    try {
      final headers = await _buildHeaders();
      response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const BackendAnalyzerException(
        code: 'timeout',
        message:
            'Backend request timed out. Ensure the FastAPI server is running.',
      );
    } catch (_) {
      throw BackendAnalyzerException(
        code: 'network_error',
        message:
            'Could not connect to the backend at $baseUrl. '
            'Start the FastAPI server (see backend/README.md) and retry.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Root JSON must be an object.');
      }
      decoded = raw;
    } catch (_) {
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: 'invalid_json',
        message:
            'Backend returned invalid JSON (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode >= 400) {
      final code = (decoded['code'] as String?) ?? 'backend_error';
      final detail = decoded['detail'];
      final message = detail is String && detail.trim().isNotEmpty
          ? detail
          : 'Backend returned HTTP ${response.statusCode}.';
      throw BackendAnalyzerException(
        statusCode: response.statusCode,
        code: code,
        message: message,
      );
    }

    return decoded;
  }
}
