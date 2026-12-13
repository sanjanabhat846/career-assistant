import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/interview_prep.dart';
import '../models/job_match_analysis.dart';
import '../models/parsed_resume.dart';
import '../repositories/auth_repository.dart';
import '../services/backend_analyzer_service.dart';
import '../services/backend_client_resolver.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// Phase 8 AI Interview Preparation screen with separate Technical,
/// Project-Based, HR, Mock Interview conversation, and History sections.
class InterviewPrepScreen extends StatefulWidget {
  final String? initialResumeText;
  final ParsedResumeData? initialParsedResume;
  final BackendAnalyzerService? analyzerService;

  const InterviewPrepScreen({
    super.key,
    this.initialResumeText,
    this.initialParsedResume,
    this.analyzerService,
  });

  @override
  State<InterviewPrepScreen> createState() => _InterviewPrepScreenState();
}

class _InterviewPrepScreenState extends State<InterviewPrepScreen> {
  BackendAnalyzerService? _resolvedService;
  BackendAnalyzerService get _service => _resolvedService ??=
      resolveBackendAnalyzerService(context, widget.analyzerService);

  final _resumeController = TextEditingController();
  final _mockAnswerController = TextEditingController();

  String _selectedRole = JobRoleConstants.supportedRoles.first;
  int _sectionIndex = 0; // 0: Technical, 1: Project, 2: HR, 3: Mock, 4: History
  bool _isGenerating = false;
  bool _isEvaluating = false;
  String? _errorMessage;
  InterviewQuestionSet? _questionSet;

  // Per-question answer controllers, MCQ selection, and evaluation results
  final Map<String, TextEditingController> _answerControllers = {};
  final Map<String, int> _selectedOptions = {};
  final Map<String, InterviewAnswerEvaluation> _evaluations = {};
  final Set<String> _evaluatingQuestionIds = {};

  // Mock interview conversation state
  int _mockIndex = 0;
  int? _mockSelectedOption;
  final List<MockInterviewMessage> _mockMessages = [];

  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialResumeText != null &&
        widget.initialResumeText!.trim().isNotEmpty) {
      _resumeController.text = widget.initialResumeText!.trim();
      _hydrated = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hydrated) {
      final storage = context.read<StorageService?>();
      final profile = context.read<AuthProvider?>()?.profile;
      if (profile != null &&
          JobRoleConstants.supportedRoles.contains(profile.targetRole.trim())) {
        _selectedRole = profile.targetRole.trim();
      }
      final latest = storage?.latestAnalysis;
      final text = storage?.savedImprovedText ??
          latest?.parsedResume?.toCombinedAnalysisText() ??
          latest?.extractedText;
      if (text != null && text.trim().isNotEmpty) {
        _resumeController.text = text.trim();
        _hydrated = true;
      }
    }
  }

  @override
  void dispose() {
    _resumeController.dispose();
    _mockAnswerController.dispose();
    for (final c in _answerControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String questionId) {
    return _answerControllers.putIfAbsent(
      questionId,
      () => TextEditingController(),
    );
  }

  Future<void> _generateQuestions() async {
    final text = _resumeController.text.trim();
    if (text.length < 20) {
      setState(() {
        _errorMessage =
            'Provide at least 20 characters of resume text to generate tailored interview questions.';
      });
      return;
    }

    final storage = context.read<StorageService?>();
    final parsed = widget.initialParsedResume ??
        storage?.savedImprovedParsed ??
        storage?.latestAnalysis?.parsedResume;

    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    try {
      final generated = await _service.generateInterviewQuestions(
        resumeText: text,
        targetRole: _selectedRole,
        parsedResume: parsed,
      );
      if (!mounted) return;
      setState(() {
        _questionSet = generated;
        _evaluations.clear();
        _selectedOptions.clear();
        _startMockSession(generated);
      });
    } on BackendAnalyzerException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not generate questions: $e');
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  void _startMockSession(InterviewQuestionSet set) {
    _mockMessages.clear();
    _mockIndex = 0;
    _mockSelectedOption = null;
    _mockAnswerController.clear();
    final queue = set.allQuestions;
    if (queue.isNotEmpty) {
      _mockMessages.add(
        MockInterviewMessage(
          isInterviewer: true,
          text:
              'Welcome to your $_selectedRole mock interview practice! '
              'Question 1 of ${queue.length}: ${queue.first.question}',
          timestamp: DateTime.now(),
        ),
      );
    }
  }

  Future<void> _submitQuestionAnswer(InterviewQuestionItem q) async {
    String answerText;
    int? selectedIdx;
    if (q.isMcq) {
      selectedIdx = _selectedOptions[q.id];
      if (selectedIdx == null) {
        setState(() {
          _errorMessage = 'Please select an option before submitting.';
        });
        return;
      }
      answerText = q.options[selectedIdx];
    } else {
      answerText = _controllerFor(q.id).text.trim();
      if (answerText.isEmpty) {
        setState(() {
          _errorMessage = 'Please enter an answer before submitting.';
        });
        return;
      }
    }

    setState(() {
      _evaluatingQuestionIds.add(q.id);
      _errorMessage = null;
    });

    try {
      final eval = await _service.evaluateInterviewAnswer(
        question: q,
        userAnswer: answerText,
        targetRole: _selectedRole,
        resumeContext: _resumeController.text,
        selectedOptionIndex: selectedIdx,
      );
      if (!mounted) return;

      context.read<StorageService?>()?.addInterviewHistory(
            InterviewHistoryEntry(
              id: '${q.id}_${DateTime.now().millisecondsSinceEpoch}',
              question: q.question,
              category: q.category,
              questionType: q.questionType,
              userAnswer: answerText,
              score: eval.score,
              feedback: eval.feedback,
              improvementSuggestions: eval.improvementSuggestions,
              evaluatedAt: DateTime.now(),
            ),
          );

      setState(() {
        _evaluations[q.id] = eval;
      });
    } on BackendAnalyzerException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Evaluation failed: $e');
    } finally {
      if (mounted) {
        setState(() => _evaluatingQuestionIds.remove(q.id));
      }
    }
  }

  Future<void> _submitMockTurn() async {
    final set = _questionSet;
    if (set == null) return;
    final queue = set.allQuestions;
    if (_mockIndex >= queue.length) return;
    final currentQ = queue[_mockIndex];

    final String answerText;
    int? selectedIdx;
    if (currentQ.isMcq) {
      selectedIdx = _mockSelectedOption;
      if (selectedIdx == null) {
        setState(() {
          _errorMessage = 'Select an MCQ option to reply in the mock interview.';
        });
        return;
      }
      answerText = currentQ.options[selectedIdx];
    } else {
      answerText = _mockAnswerController.text.trim();
      if (answerText.isEmpty) {
        setState(() {
          _errorMessage = 'Type your mock interview response first.';
        });
        return;
      }
    }

    setState(() {
      _isEvaluating = true;
      _errorMessage = null;
      _mockMessages.add(
        MockInterviewMessage(
          isInterviewer: false,
          text: answerText,
          timestamp: DateTime.now(),
        ),
      );
    });

    try {
      final eval = await _service.evaluateInterviewAnswer(
        question: currentQ,
        userAnswer: answerText,
        targetRole: _selectedRole,
        resumeContext: _resumeController.text,
        selectedOptionIndex: selectedIdx,
      );
      if (!mounted) return;

      context.read<StorageService?>()?.addInterviewHistory(
            InterviewHistoryEntry(
              id: 'mock_${currentQ.id}_${DateTime.now().millisecondsSinceEpoch}',
              question: currentQ.question,
              category: currentQ.category,
              questionType: currentQ.questionType,
              userAnswer: answerText,
              score: eval.score,
              feedback: eval.feedback,
              improvementSuggestions: eval.improvementSuggestions,
              evaluatedAt: DateTime.now(),
            ),
          );

      setState(() {
        _mockMessages.add(
          MockInterviewMessage(
            isInterviewer: true,
            text: eval.feedback,
            evaluation: eval,
            timestamp: DateTime.now(),
          ),
        );
        _mockAnswerController.clear();
        _mockSelectedOption = null;
        _mockIndex += 1;
        if (_mockIndex < queue.length) {
          _mockMessages.add(
            MockInterviewMessage(
              isInterviewer: true,
              text:
                  'Question ${_mockIndex + 1} of ${queue.length}: ${queue[_mockIndex].question}',
              timestamp: DateTime.now(),
            ),
          );
        } else {
          _mockMessages.add(
            MockInterviewMessage(
              isInterviewer: true,
              text:
                  'Mock interview round complete! Review your performance in the History tab.',
              timestamp: DateTime.now(),
            ),
          );
        }
      });
    } on BackendAnalyzerException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Evaluation failed: $e');
    } finally {
      if (mounted) {
        setState(() => _isEvaluating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final storage = context.watch<StorageService?>();
    final set = _questionSet;

    final tabs = [
      (label: 'Technical', icon: Icons.code_outlined),
      (label: 'Project-Based', icon: Icons.folder_open_outlined),
      (label: 'HR', icon: Icons.groups_outlined),
      (label: 'Mock Interview', icon: Icons.chat_bubble_outline),
      (
        label: 'History (${storage?.interviewHistory.length ?? 0})',
        icon: Icons.history
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('AI Interview Preparation')),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.record_voice_over_outlined,
                            color: theme.colorScheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Resume & Role Interview Coach',
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Generate Technical (including MCQs), Project-based, and HR questions '
                      'from your resume, submit answers for AI practice feedback, or run a Mock Interview.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    AppDropdownField<String>(
                      value: _selectedRole,
                      label: 'Target Job Role',
                      prefixIcon: Icons.badge_outlined,
                      items: JobRoleConstants.supportedRoles,
                      itemLabel: (r) => r,
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedRole = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _resumeController,
                      label: 'Resume Context',
                      hint:
                          'Pre-filled from your latest uploaded PDF, or paste resume text...',
                      prefixIcon: Icons.description_outlined,
                      maxLines: 4,
                    ),
                    const SizedBox(height: 14),
                    AppButton(
                      label: 'Generate Interview Questions',
                      icon: Icons.auto_awesome_outlined,
                      fullWidth: true,
                      isLoading: _isGenerating,
                      onPressed: _isGenerating ? null : _generateQuestions,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppErrorBanner(
                isWarning: true,
                message: set?.disclaimer ??
                    'AI practice questions and evaluations are for preparation only and are not a guaranteed recruiter assessment.',
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                AppErrorBanner(
                  message: _errorMessage!,
                  onDismiss: () => setState(() => _errorMessage = null),
                ),
              ],
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (int i = 0; i < tabs.length; i++)
                      ChoiceChip(
                        avatar: Icon(tabs[i].icon, size: 18),
                        label: Text(tabs[i].label),
                        selected: _sectionIndex == i,
                        onSelected: (_) => setState(() => _sectionIndex = i),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_isGenerating)
                const AppLoadingIndicator(
                  message:
                      'Generating technical, project-based, and HR questions...',
                )
              else if (_sectionIndex == 4)
                _InterviewHistorySection(
                  entries: storage?.interviewHistory ?? const [],
                  averageScore: storage?.averageInterviewScore ?? 0,
                )
              else if (set == null)
                AppEmptyState(
                  icon: Icons.quiz_outlined,
                  title: 'No Interview Questions Yet',
                  description:
                      'Select your target role and tap Generate Interview Questions to start practicing.',
                  actionLabel: 'Generate Questions',
                  onAction: _generateQuestions,
                )
              else if (_sectionIndex == 0)
                _QuestionSectionList(
                  title: 'Technical Questions (${set.targetRole})',
                  questions: set.technicalQuestions,
                  answerControllers: _answerControllers,
                  selectedOptions: _selectedOptions,
                  evaluations: _evaluations,
                  evaluatingIds: _evaluatingQuestionIds,
                  controllerFor: _controllerFor,
                  onSelectOption: (id, idx) =>
                      setState(() => _selectedOptions[id] = idx),
                  onSubmit: _submitQuestionAnswer,
                )
              else if (_sectionIndex == 1)
                _QuestionSectionList(
                  title: 'Project-Based Questions',
                  questions: set.projectQuestions,
                  answerControllers: _answerControllers,
                  selectedOptions: _selectedOptions,
                  evaluations: _evaluations,
                  evaluatingIds: _evaluatingQuestionIds,
                  controllerFor: _controllerFor,
                  onSelectOption: (id, idx) =>
                      setState(() => _selectedOptions[id] = idx),
                  onSubmit: _submitQuestionAnswer,
                )
              else if (_sectionIndex == 2)
                _QuestionSectionList(
                  title: 'HR & Behavioral Questions',
                  questions: set.hrQuestions,
                  answerControllers: _answerControllers,
                  selectedOptions: _selectedOptions,
                  evaluations: _evaluations,
                  evaluatingIds: _evaluatingQuestionIds,
                  controllerFor: _controllerFor,
                  onSelectOption: (id, idx) =>
                      setState(() => _selectedOptions[id] = idx),
                  onSubmit: _submitQuestionAnswer,
                )
              else
                _MockInterviewConversation(
                  messages: _mockMessages,
                  currentQuestion: _mockIndex < set.allQuestions.length
                      ? set.allQuestions[_mockIndex]
                      : null,
                  selectedOption: _mockSelectedOption,
                  answerController: _mockAnswerController,
                  isEvaluating: _isEvaluating,
                  onSelectOption: (idx) =>
                      setState(() => _mockSelectedOption = idx),
                  onSubmitTurn: _submitMockTurn,
                  onRestart: () => setState(() => _startMockSession(set)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestionSectionList extends StatelessWidget {
  final String title;
  final List<InterviewQuestionItem> questions;
  final Map<String, TextEditingController> answerControllers;
  final Map<String, int> selectedOptions;
  final Map<String, InterviewAnswerEvaluation> evaluations;
  final Set<String> evaluatingIds;
  final TextEditingController Function(String id) controllerFor;
  final void Function(String id, int idx) onSelectOption;
  final Future<void> Function(InterviewQuestionItem q) onSubmit;

  const _QuestionSectionList({
    required this.title,
    required this.questions,
    required this.answerControllers,
    required this.selectedOptions,
    required this.evaluations,
    required this.evaluatingIds,
    required this.controllerFor,
    required this.onSelectOption,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final q in questions) ...[
          _QuestionCard(
            question: q,
            controller: controllerFor(q.id),
            selectedOption: selectedOptions[q.id],
            evaluation: evaluations[q.id],
            isEvaluating: evaluatingIds.contains(q.id),
            onSelectOption: (idx) => onSelectOption(q.id, idx),
            onSubmit: () => onSubmit(q),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final InterviewQuestionItem question;
  final TextEditingController controller;
  final int? selectedOption;
  final InterviewAnswerEvaluation? evaluation;
  final bool isEvaluating;
  final ValueChanged<int> onSelectOption;
  final VoidCallback onSubmit;

  const _QuestionCard({
    required this.question,
    required this.controller,
    required this.selectedOption,
    required this.evaluation,
    required this.isEvaluating,
    required this.onSelectOption,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(question.isMcq ? 'Multiple Choice' : 'Open-Ended'),
              ),
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(question.focusArea),
              ),
              if (question.projectReference != null &&
                  question.projectReference!.isNotEmpty)
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.folder_outlined, size: 16),
                  label: Text('Project: ${question.projectReference!}'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(question.question, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          if (question.isMcq)
            Column(
              children: [
                for (int i = 0; i < question.options.length; i++)
                  RadioListTile<int>(
                    contentPadding: EdgeInsets.zero,
                    value: i,
                    groupValue: selectedOption,
                    onChanged: (val) {
                      if (val != null) onSelectOption(val);
                    },
                    title: Text(question.options[i]),
                  ),
              ],
            )
          else
            AppTextField(
              controller: controller,
              label: 'Your Answer',
              hint: 'Explain your approach, trade-offs, or STAR example...',
              maxLines: 4,
            ),
          const SizedBox(height: 12),
          AppButton(
            label: 'Submit Answer for AI Feedback',
            icon: Icons.send_outlined,
            isLoading: isEvaluating,
            onPressed: isEvaluating ? null : onSubmit,
          ),
          if (evaluation != null) ...[
            const SizedBox(height: 14),
            _EvaluationResultBox(evaluation: evaluation!),
          ],
        ],
      ),
    );
  }
}

class _EvaluationResultBox extends StatelessWidget {
  final InterviewAnswerEvaluation evaluation;

  const _EvaluationResultBox({required this.evaluation});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scoreColor = evaluation.score >= 75
        ? AppTheme.successGreen
        : evaluation.score >= 50
            ? AppTheme.primaryBlue
            : AppTheme.warningAmber;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scoreColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scoreColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Practice Score: ${evaluation.score} / 100',
                style: theme.textTheme.titleMedium?.copyWith(color: scoreColor),
              ),
              if (evaluation.isCorrect != null) ...[
                const SizedBox(width: 10),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    evaluation.isCorrect! ? 'Correct Option' : 'Incorrect Option',
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(evaluation.feedback, style: theme.textTheme.bodyMedium),
          if (evaluation.strengths.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Strengths:', style: theme.textTheme.bodySmall),
            for (final s in evaluation.strengths)
              Text('• $s', style: theme.textTheme.bodySmall),
          ],
          if (evaluation.improvementSuggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Improvement Suggestions:', style: theme.textTheme.bodySmall),
            for (final imp in evaluation.improvementSuggestions)
              Text('• $imp', style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 8),
          Text(
            evaluation.disclaimer,
            style: theme.textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _MockInterviewConversation extends StatelessWidget {
  final List<MockInterviewMessage> messages;
  final InterviewQuestionItem? currentQuestion;
  final int? selectedOption;
  final TextEditingController answerController;
  final bool isEvaluating;
  final ValueChanged<int> onSelectOption;
  final VoidCallback onSubmitTurn;
  final VoidCallback onRestart;

  const _MockInterviewConversation({
    required this.messages,
    required this.currentQuestion,
    required this.selectedOption,
    required this.answerController,
    required this.isEvaluating,
    required this.onSelectOption,
    required this.onSubmitTurn,
    required this.onRestart,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Mock Interview Session', style: theme.textTheme.titleLarge),
              TextButton.icon(
                onPressed: onRestart,
                icon: const Icon(Icons.replay, size: 18),
                label: const Text('Restart'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final msg in messages) ...[
            Align(
              alignment: msg.isInterviewer
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 620),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: msg.isInterviewer
                      ? theme.colorScheme.primary.withValues(alpha: 0.1)
                      : theme.colorScheme.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.isInterviewer ? 'AI Interviewer' : 'You',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(msg.text, style: theme.textTheme.bodyMedium),
                    if (msg.evaluation != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Score: ${msg.evaluation!.score} / 100',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (currentQuestion != null) ...[
            const Divider(height: 24),
            if (currentQuestion!.isMcq)
              Column(
                children: [
                  for (int i = 0; i < currentQuestion!.options.length; i++)
                    RadioListTile<int>(
                      contentPadding: EdgeInsets.zero,
                      value: i,
                      groupValue: selectedOption,
                      onChanged: (val) {
                        if (val != null) onSelectOption(val);
                      },
                      title: Text(currentQuestion!.options[i]),
                    ),
                ],
              )
            else
              AppTextField(
                controller: answerController,
                label: 'Mock Interview Response',
                hint: 'Type your answer as you would speak it...',
                maxLines: 3,
              ),
            const SizedBox(height: 12),
            AppButton(
              label: 'Send Response',
              icon: Icons.send,
              fullWidth: true,
              isLoading: isEvaluating,
              onPressed: isEvaluating ? null : onSubmitTurn,
            ),
          ],
        ],
      ),
    );
  }
}

class _InterviewHistorySection extends StatelessWidget {
  final List<InterviewHistoryEntry> entries;
  final int averageScore;

  const _InterviewHistorySection({
    required this.entries,
    required this.averageScore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (entries.isEmpty) {
      return const AppEmptyState(
        icon: Icons.history,
        title: 'No Interview Attempts Yet',
        description:
            'Submit answers in Technical, Project-Based, HR, or Mock Interview tabs to track your performance history.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Interview Performance History',
                      style: theme.textTheme.titleMedium),
                  Text(
                    '${entries.length} evaluated practice response(s)',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              Text(
                'Avg: $averageScore%',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final entry in entries) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(entry.category.toUpperCase()),
                    ),
                    const Spacer(),
                    Text(
                      '${entry.score} / 100',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(entry.question, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Your Answer: ${entry.userAnswer}',
                    style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                Text(entry.feedback, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
