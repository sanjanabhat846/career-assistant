import 'dart:convert';

import 'package:career_assistant/models/resume_improvement.dart';
import 'package:career_assistant/screens/resume_improve_screen.dart';
import 'package:career_assistant/services/backend_analyzer_service.dart';
import 'package:career_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> _sampleImproveJson() => {
      'target_role': 'Flutter Developer',
      'improved_summary':
          'Computer Science graduate experienced in building Flutter apps and Python APIs.',
      'suggestions': [
        {
          'id': 'sug_1',
          'category': 'project',
          'title': 'Strengthen Project Bullet',
          'original_text': 'Did a resume matcher project in Flutter.',
          'improved_text':
              'Engineered a cross-platform Resume Matcher application in Flutter.',
          'reason': 'Uses a stronger action verb and clarifies product scope.',
          'action_verbs_suggested': ['Engineered', 'Implemented'],
          'factual_preservation_note':
              'Preserves original Flutter project without inventing metrics.',
        },
        {
          'id': 'sug_2',
          'category': 'internship',
          'title': 'Polish Internship Bullet',
          'original_text': 'Helped with backend APIs during internship.',
          'improved_text':
              'Developed and tested Python REST API endpoints during internship.',
          'reason': 'Improves clarity and action ownership.',
          'action_verbs_suggested': ['Developed', 'Tested'],
          'factual_preservation_note': 'No unverified metrics added.',
        },
      ],
      'grammar_and_readability_notes': [
        'Use consistent past tense for completed projects and internships.',
      ],
      'role_specific_tips': [
        'Highlight Flutter state management and widget testing.',
      ],
      'provider': 'openai',
      'model': 'gpt-4o-mini',
      'disclaimer':
          'Rewrites preserve original facts without inventing claims.',
    };

void main() {
  group('ResumeImprovementResult & BackendAnalyzerService.improveResume', () {
    test('parses valid improvement JSON and applies only accepted suggestions',
        () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/v1/improve-resume');
        return http.Response(jsonEncode(_sampleImproveJson()), 200);
      });

      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );

      final result = await service.improveResume(
        resumeText:
            'Did a resume matcher project in Flutter.\nHelped with backend APIs during internship.',
        targetRole: 'Flutter Developer',
      );

      expect(result.suggestions.length, 2);

      final applied = result.applyAccepted(
        baseResumeText:
            'Did a resume matcher project in Flutter.\nHelped with backend APIs during internship.',
        decisions: {
          'sug_1': SuggestionDecision.accepted,
          'sug_2': SuggestionDecision.rejected,
        },
      );

      expect(
        applied.updatedText,
        contains(
          'Engineered a cross-platform Resume Matcher application in Flutter.',
        ),
      );
      expect(
        applied.updatedText,
        contains('Helped with backend APIs during internship.'),
      );
      expect(
        applied.updatedText,
        isNot(contains('Developed and tested Python REST API endpoints')),
      );
    });
  });

  group('ResumeImproveScreen Before-and-After UI', () {
    testWidgets(
        'validates short input, renders before/after comparison, accept/reject, and saves',
        (tester) async {
      final client = MockClient((request) async {
        return http.Response(jsonEncode(_sampleImproveJson()), 200);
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
            home: ResumeImproveScreen(analyzerService: service),
          ),
        ),
      );

      // Validation error when resume text is empty
      final generateBtn =
          find.widgetWithText(ElevatedButton, 'Generate Improvements');
      await tester.ensureVisible(generateBtn);
      await tester.tap(generateBtn);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('at least 20 characters'),
        findsOneWidget,
      );

      // Enter resume text and generate improvements
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Resume Text to Improve'),
        'Did a resume matcher project in Flutter.\nHelped with backend APIs during internship.',
      );
      await tester.ensureVisible(generateBtn);
      await tester.tap(generateBtn);
      await tester.pumpAndSettle();

      expect(find.text('Before & After Suggestions (2)'), findsOneWidget);
      expect(find.text('Before (Original)'), findsNWidgets(2));
      expect(find.text('After (Improved)'), findsNWidgets(2));
      expect(find.text('Grammar & Readability Notes'), findsOneWidget);
      expect(find.text('Role-Specific Recommendations'), findsOneWidget);

      // Accept first suggestion, reject second
      final acceptButtons = find.text('Accept');
      await tester.ensureVisible(acceptButtons.first);
      await tester.tap(acceptButtons.first);
      await tester.pumpAndSettle();

      final rejectButtons = find.text('Reject');
      await tester.ensureVisible(rejectButtons.last);
      await tester.tap(rejectButtons.last);
      await tester.pumpAndSettle();

      expect(find.text('1 accepted'), findsOneWidget);
      expect(find.text('1 rejected'), findsOneWidget);

      // Save improved content
      final saveBtn =
          find.widgetWithText(ElevatedButton, 'Save Improved Content');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Saved Improved Resume'), findsOneWidget);
      expect(
        storage.savedImprovedText,
        contains(
          'Engineered a cross-platform Resume Matcher application in Flutter.',
        ),
      );
      expect(
        storage.savedImprovedText,
        contains('Helped with backend APIs during internship.'),
      );
    });
  });
}
