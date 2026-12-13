import 'dart:convert';

import 'package:career_assistant/screens/interview_prep_screen.dart';
import 'package:career_assistant/services/backend_analyzer_service.dart';
import 'package:career_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> _sampleQuestionsJson() => {
      'target_role': 'Flutter Developer',
      'technical_questions': [
        {
          'id': 'tech_1',
          'category': 'technical',
          'question_type': 'mcq',
          'question': 'Which widget builds responsive layouts based on constraints?',
          'project_reference': null,
          'options': ['Text', 'LayoutBuilder', 'Divider', 'Spacer'],
          'correct_option_index': 1,
          'focus_area': 'Responsive UI',
        },
      ],
      'project_questions': [
        {
          'id': 'proj_1',
          'category': 'project',
          'question_type': 'open_ended',
          'question': 'How did you validate PDFs in your Resume Matcher project?',
          'project_reference': 'Resume Matcher App',
          'options': [],
          'correct_option_index': null,
          'focus_area': 'PDF Parsing',
        },
      ],
      'hr_questions': [
        {
          'id': 'hr_1',
          'category': 'hr',
          'question_type': 'open_ended',
          'question': 'Describe a challenge you overcame during a tight deadline.',
          'project_reference': null,
          'options': [],
          'correct_option_index': null,
          'focus_area': 'Adaptability',
        },
      ],
      'provider': 'openai',
      'model': 'gpt-4o-mini',
      'disclaimer':
          'Practice questions and AI evaluations are for interview preparation only and are not a guaranteed recruiter assessment.',
    };

Map<String, dynamic> _sampleEvalJson() => {
      'score': 88,
      'is_correct': true,
      'feedback': 'Accurate answer explaining constraints-based layout handling.',
      'strengths': ['Correctly identified LayoutBuilder.'],
      'improvement_suggestions': ['Mention MediaQuery breakpoints as well.'],
      'sample_strong_points': ['BoxConstraints', 'Breakpoints'],
      'provider': 'openai',
      'model': 'gpt-4o-mini',
      'disclaimer':
          'AI-generated practice evaluation is for self-study only and is not a guaranteed recruiter assessment.',
    };

void main() {
  testWidgets(
      'InterviewPrepScreen generates Technical/Project/HR sections, evaluates MCQ, runs Mock Interview, and records History',
      (tester) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/interview/generate') {
        return http.Response(jsonEncode(_sampleQuestionsJson()), 200);
      }
      if (request.url.path == '/api/v1/interview/evaluate') {
        return http.Response(jsonEncode(_sampleEvalJson()), 200);
      }
      return http.Response('{}', 404);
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
          home: InterviewPrepScreen(
            initialResumeText:
                'Priya Sharma\nSkills: Flutter, Dart\nProjects: Resume Matcher App',
            analyzerService: service,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Generate interview questions
    final generateBtn =
        find.widgetWithText(ElevatedButton, 'Generate Interview Questions');
    await tester.ensureVisible(generateBtn);
    await tester.tap(generateBtn);
    await tester.pumpAndSettle();

    // Verify Technical MCQ rendered and disclaimer shown
    expect(find.text('Technical Questions (Flutter Developer)'), findsOneWidget);
    expect(find.text('Multiple Choice'), findsOneWidget);
    expect(find.text('LayoutBuilder'), findsOneWidget);
    expect(
      find.textContaining('not a guaranteed recruiter assessment'),
      findsOneWidget,
    );

    // Select MCQ option & submit for AI feedback
    await tester.ensureVisible(find.text('LayoutBuilder'));
    await tester.tap(find.text('LayoutBuilder'));
    await tester.pumpAndSettle();

    final submitBtn =
        find.widgetWithText(ElevatedButton, 'Submit Answer for AI Feedback');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(find.text('Practice Score: 88 / 100'), findsOneWidget);
    expect(find.text('Correct Option'), findsOneWidget);

    // Check Project-Based section
    await tester.ensureVisible(find.text('Project-Based'));
    await tester.tap(find.text('Project-Based'));
    await tester.pumpAndSettle();
    expect(find.text('Project: Resume Matcher App'), findsOneWidget);

    // Check HR section
    await tester.ensureVisible(find.text('HR'));
    await tester.tap(find.text('HR'));
    await tester.pumpAndSettle();
    expect(find.text('HR & Behavioral Questions'), findsOneWidget);

    // Check Mock Interview conversation interface
    await tester.ensureVisible(find.text('Mock Interview'));
    await tester.tap(find.text('Mock Interview'));
    await tester.pumpAndSettle();
    expect(find.text('Mock Interview Session'), findsOneWidget);
    expect(find.text('AI Interviewer'), findsOneWidget);

    await tester.ensureVisible(find.text('LayoutBuilder'));
    await tester.tap(find.text('LayoutBuilder'));
    await tester.pumpAndSettle();

    final sendBtn = find.widgetWithText(ElevatedButton, 'Send Response');
    await tester.ensureVisible(sendBtn);
    await tester.tap(sendBtn);
    await tester.pumpAndSettle();

    expect(find.text('Score: 88 / 100'), findsOneWidget);

    // Check Performance History tab
    await tester.ensureVisible(find.textContaining('History (2)'));
    await tester.tap(find.textContaining('History (2)'));
    await tester.pumpAndSettle();

    expect(find.text('Interview Performance History'), findsOneWidget);
    expect(find.text('Avg: 88%'), findsOneWidget);
    expect(storage.interviewHistory.length, 2);
  });
}
