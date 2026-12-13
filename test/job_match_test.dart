import 'dart:convert';

import 'package:career_assistant/models/job_match_analysis.dart';
import 'package:career_assistant/screens/career_screen.dart';
import 'package:career_assistant/services/backend_analyzer_service.dart';
import 'package:career_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> _sampleJobMatchJson() => {
      'target_role': 'AI Engineer',
      'available_roles': JobRoleConstants.supportedRoles,
      'compatibility_score': 62,
      'extracted_required_skills': [
        'Python',
        'LLM & Prompt Engineering',
        'RAG',
        'FastAPI',
        'REST API',
        'Docker',
        'Git',
      ],
      'extracted_qualifications': [
        {
          'requirement': "Bachelor's degree in Computer Science",
          'status': 'met',
          'evidence': 'Relevant degree detected in resume.',
        },
      ],
      'matching_skills': [
        {
          'skill': 'Python',
          'status': 'matched',
          'evidence': 'Applied in Projects: "Built FastAPI backend in Python"',
        },
        {
          'skill': 'FastAPI',
          'status': 'matched',
          'evidence': 'Applied in Projects: "Built FastAPI backend in Python"',
        },
      ],
      'partially_demonstrated_skills': [
        {
          'skill': 'Docker',
          'status': 'partial',
          'evidence':
              'Mentioned in Skills without applied project or work experience evidence.',
          'recommendation': 'Add a concrete project bullet demonstrating Docker.',
        },
      ],
      'missing_skills': [
        {
          'skill': 'RAG',
          'status': 'missing',
          'evidence': 'Not detected in resume text.',
          'recommendation': 'Learn RAG and build a portfolio artifact using it.',
        },
      ],
      'recommended_skills_to_learn': ['RAG', 'Docker'],
      'recommended_projects': [
        {
          'title': 'Document Q&A Copilot with RAG & FastAPI',
          'description':
              'Build a PDF Q&A service using Python, FastAPI, RAG, and Docker.',
          'target_skills': ['Python', 'RAG', 'FastAPI', 'Docker'],
          'estimated_scope': '2-3 weeks',
        },
      ],
      'scoring_explanation': {
        'formula':
            'Compatibility = (80% × Skills Score) + (20% × Qualifications Score)',
        'skills_score': 52,
        'qualifications_score': 100,
        'skills_weight': 0.8,
        'qualifications_weight': 0.2,
        'matched_credit': 2.0,
        'partial_credit': 0.5,
        'total_required_skills': 7,
        'notes': [
          '2 skill(s) demonstrated in experience/projects (1.0 credit each = 2.0).',
          '1 skill(s) mentioned without applied evidence (0.5 credit each = 0.5).',
        ],
      },
      'ai_enriched': false,
    };

void main() {
  group('JobMatchAnalysis & BackendAnalyzerService.matchJob', () {
    test('parses job match response and supports all 7 role constants', () async {
      expect(JobRoleConstants.supportedRoles.length, 7);
      expect(
        JobRoleConstants.supportedRoles,
        containsAll([
          'AI Engineer',
          'Machine Learning Engineer',
          'Data Analyst',
          'Python Developer',
          'Software Developer',
          'Flutter Developer',
          'Data Scientist',
        ]),
      );

      final client = MockClient((request) async {
        expect(request.url.path, '/api/v1/job-match');
        final sent = jsonDecode(request.body) as Map<String, dynamic>;
        expect(sent['target_role'], 'AI Engineer');
        expect(sent['job_description'], contains('FastAPI'));
        return http.Response(jsonEncode(_sampleJobMatchJson()), 200);
      });

      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );

      final result = await service.matchJob(
        resumeText: 'Aarav Mehta\nProjects: Built FastAPI backend in Python.',
        jobDescription: 'Need Python, FastAPI, RAG, Docker',
        targetRole: 'AI Engineer',
      );

      expect(result.compatibilityScore, 62);
      expect(result.matchingSkills.map((e) => e.skill), ['Python', 'FastAPI']);
      expect(
        result.partiallyDemonstratedSkills.map((e) => e.skill),
        ['Docker'],
      );
      expect(result.missingSkills.map((e) => e.skill), ['RAG']);
      expect(result.scoringExplanation.partialCredit, 0.5);
      expect(result.recommendedProjects.first.title, contains('RAG'));
    });
  });

  group('CareerScreen Visual Skill Comparison Dashboard', () {
    testWidgets(
        'renders role dropdown, pastes JD, runs match, and shows visual skill dashboard',
        (tester) async {
      final client = MockClient((request) async {
        return http.Response(jsonEncode(_sampleJobMatchJson()), 200);
      });
      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => StorageService(),
          child: MaterialApp(
            home: CareerScreen(analyzerService: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 7 roles are available in the Target Role dropdown
      await tester.tap(find.text('AI Engineer'));
      await tester.pumpAndSettle();
      expect(find.text('Machine Learning Engineer'), findsOneWidget);
      expect(find.text('Data Analyst'), findsOneWidget);
      expect(find.text('Python Developer'), findsOneWidget);
      expect(find.text('Software Developer'), findsOneWidget);
      expect(find.text('Flutter Developer'), findsOneWidget);
      expect(find.text('Data Scientist'), findsOneWidget);
      await tester.tap(find.text('AI Engineer').last);
      await tester.pumpAndSettle();

      // Paste JD and resume text
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Job Description (Optional when Role is selected)',
        ),
        'Looking for AI Engineer with Python, FastAPI, RAG, Docker.',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Resume Text for Matching'),
        'Aarav Mehta\nSkills: Python, FastAPI, Docker\nProjects: Built FastAPI API in Python.',
      );

      final analyzeBtn =
          find.widgetWithText(ElevatedButton, 'Analyze Job Compatibility');
      await tester.ensureVisible(analyzeBtn);
      await tester.tap(analyzeBtn);
      await tester.pumpAndSettle();

      expect(find.text('Visual Skill Comparison Dashboard'), findsOneWidget);
      expect(find.text('62%'), findsOneWidget);
      expect(find.text('Skill Coverage Overview'), findsOneWidget);
      expect(find.text('How Your Score Was Calculated'), findsOneWidget);
      expect(find.text('Matching Skills (2)'), findsOneWidget);
      expect(find.text('Partially Demonstrated (1)'), findsOneWidget);
      expect(find.text('Missing Skills (1)'), findsOneWidget);
      expect(find.text('Recommended Skills to Learn'), findsOneWidget);
      expect(find.text('Recommended Portfolio Projects'), findsOneWidget);
      expect(
        find.text('Document Q&A Copilot with RAG & FastAPI'),
        findsOneWidget,
      );
    });
  });
}
