import 'dart:convert';

import 'package:career_assistant/models/career_roadmap.dart';
import 'package:career_assistant/screens/career_screen.dart';
import 'package:career_assistant/services/backend_analyzer_service.dart';
import 'package:career_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> _sampleJobsJson() => {
      'jobs': [
        {
          'id': 'sample_flutter_1',
          'title': 'Flutter Developer (Sample Reference)',
          'company': 'Google Careers Portal',
          'location': 'Bengaluru, India',
          'experience_level': 'Entry Level (0-2 yrs)',
          'experience_bucket': 'entry',
          'required_skills': ['Flutter', 'Dart', 'REST API', 'Testing'],
          'compatibility_percentage': 75,
          'matched_skills': ['Flutter', 'Dart', 'REST API'],
          'missing_skills': ['Testing'],
          'apply_url': 'https://www.google.com/about/careers/applications/',
          'apply_link_label': 'Official Career Portal (Sample)',
          'is_sample': true,
          'source': 'sample_reference',
        },
      ],
      'using_sample_data': true,
      'data_notice':
          'Showing clearly labeled Sample Reference Listings because no external job API is configured.',
      'applied_filters': {
        'role': 'Flutter Developer',
        'location': 'India',
        'experience_level': 'entry',
      },
    };

Map<String, dynamic> _sampleRoadmapJson() => {
      'target_career': 'AI Engineer',
      'available_careers': ['AI Engineer', 'Flutter Developer'],
      'missing_technical_skills': ['RAG', 'Docker'],
      'covered_skills': ['Python', 'FastAPI'],
      'milestones': [
        {
          'id': 'ai_engineer_m1',
          'stage': 'Stage 1: Foundations',
          'title': 'Master Core Prerequisites for AI Engineer',
          'description': 'Build fluency in Python and LLM prompting.',
          'skills_covered': ['Python', 'LLM & Prompt Engineering'],
          'estimated_duration': '2-3 weeks',
          'resources': [
            {
              'title': 'Official Python Tutorial',
              'provider': 'Python.org',
              'url': 'https://docs.python.org/3/tutorial/',
              'skill': 'Python',
            },
          ],
        },
        {
          'id': 'ai_engineer_m2',
          'stage': 'Stage 2: Core Engineering Stack',
          'title': 'Apply RAG & FastAPI in Real Workflows',
          'description': 'Build retrieval endpoints with FastAPI.',
          'skills_covered': ['RAG', 'FastAPI'],
          'estimated_duration': '3-4 weeks',
          'resources': [],
        },
      ],
      'recommended_projects': [
        {
          'title': 'Document Q&A Copilot with RAG & FastAPI',
          'description': 'Build a PDF Q&A service using Python and FastAPI.',
          'target_skills': ['Python', 'RAG', 'FastAPI'],
          'estimated_scope': '2-3 weeks',
        },
      ],
    };

void main() {
  group('Models & BackendAnalyzerService Phase 7', () {
    test('fetchJobRecommendations and fetchCareerRoadmap parse payloads cleanly',
        () async {
      final client = MockClient((request) async {
        if (request.url.path == '/api/v1/job-recommendations') {
          return http.Response(jsonEncode(_sampleJobsJson()), 200);
        }
        if (request.url.path == '/api/v1/career-roadmap') {
          return http.Response(jsonEncode(_sampleRoadmapJson()), 200);
        }
        return http.Response('{}', 404);
      });

      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );

      final jobsResult = await service.fetchJobRecommendations(
        resumeSkills: ['Flutter', 'Dart', 'REST API'],
        role: 'Flutter Developer',
        location: 'India',
        experienceLevel: 'entry',
      );
      expect(jobsResult.usingSampleData, isTrue);
      expect(jobsResult.jobs.single.isSample, isTrue);
      expect(jobsResult.jobs.single.compatibilityPercentage, 75);

      final roadmap = await service.fetchCareerRoadmap(
        targetCareer: 'AI Engineer',
        resumeSkills: ['Python', 'FastAPI'],
      );
      expect(roadmap.targetCareer, 'AI Engineer');
      expect(roadmap.missingTechnicalSkills, ['RAG', 'Docker']);
      expect(roadmap.milestones.length, 2);
    });

    test('StorageService tracks milestone completion and calculates progress', () {
      final storage = StorageService();
      final roadmap = CareerRoadmapResult.fromJson(_sampleRoadmapJson());

      expect(storage.completedCountFor(roadmap), 0);
      expect(storage.progressFor(roadmap), 0);

      storage.toggleMilestone('ai_engineer_m1');
      expect(storage.completedCountFor(roadmap), 1);
      expect(storage.progressFor(roadmap), 0.5);
    });
  });

  group('CareerScreen Phase 7 UI', () {
    testWidgets(
        'renders Job Recommendations with filters, sample notice, and compatibility',
        (tester) async {
      final client = MockClient((request) async {
        return http.Response(jsonEncode(_sampleJobsJson()), 200);
      });
      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => StorageService(),
          child: MaterialApp(
            home: CareerScreen(
              initialSectionIndex: 1,
              analyzerService: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Find Recommended Jobs'),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Sample Reference Listings'), findsOneWidget);
      expect(find.text('Flutter Developer (Sample Reference)'), findsOneWidget);
      expect(find.text('Google Careers Portal'), findsOneWidget);
      expect(find.text('75% Match'), findsOneWidget);
      expect(find.text('Sample Listing'), findsOneWidget);
      expect(find.text('Official Career Portal (Sample)'), findsOneWidget);
    });

    testWidgets(
        'renders Career Roadmap, missing skills, resources, projects, and milestone progress',
        (tester) async {
      final client = MockClient((request) async {
        return http.Response(jsonEncode(_sampleRoadmapJson()), 200);
      });
      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );
      final storage = StorageService();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: storage,
          child: MaterialApp(
            home: CareerScreen(
              initialSectionIndex: 2,
              analyzerService: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Generate Learning Roadmap'),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI Engineer Progress'), findsOneWidget);
      expect(find.text('0 of 2 milestones completed'), findsOneWidget);
      expect(find.text('Missing Technical Skills to Learn'), findsOneWidget);
      expect(find.text('Official Python Tutorial'), findsOneWidget);
      expect(
        find.text('Document Q&A Copilot with RAG & FastAPI'),
        findsOneWidget,
      );

      // Toggle first milestone checkbox and confirm progress updates to 50%
      final checkbox = find.byType(Checkbox).first;
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      expect(find.text('1 of 2 milestones completed'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
    });
  });
}
