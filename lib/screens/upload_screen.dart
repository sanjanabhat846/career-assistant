import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/ai_resume_analysis.dart';
import '../models/parsed_resume.dart';
import '../repositories/cloud_resume_repository.dart';
import '../services/ai_service.dart';
import '../services/backend_analyzer_service.dart';
import '../services/backend_client_resolver.dart';
import '../services/pdf_extraction_service.dart';
import '../services/pdf_file_picker.dart';
import '../services/resume_parser_service.dart';
import '../services/storage_service.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';
import 'result_screen.dart';

/// Selected file payload returned by file picking.
typedef PickedPdfFile = ({String name, Uint8List? bytes});

/// Optional callback override for picking a PDF file (primarily for testing).
typedef PdfPickerCallback = Future<PickedPdfFile?> Function();

/// Resume PDF upload, validation, multi-page extraction, structured preview,
/// and inline editing screen.
class UploadScreen extends StatefulWidget {
  final PdfPickerCallback? pickPdfOverride;
  final PdfExtractionService? extractionService;
  final BackendAnalyzerService? analyzerService;

  const UploadScreen({
    super.key,
    this.pickPdfOverride,
    this.extractionService,
    this.analyzerService,
  });

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  late final PdfExtractionService _extractionService =
      widget.extractionService ?? PdfExtractionService();
  BackendAnalyzerService? _resolvedAnalyzerService;
  BackendAnalyzerService get _analyzerService => _resolvedAnalyzerService ??=
      resolveBackendAnalyzerService(context, widget.analyzerService);

  ResumeFileInfo? _fileInfo;
  Uint8List? _lastPdfBytes;
  String? _selectedFileName;
  String _extractedText = '';
  ParsedResumeData? _parsedResume;
  bool _isEditing = false;
  bool _showRawText = false;
  bool _isPicking = false;
  bool _isAnalyzing = false;
  String? _errorMessage;

  // Controllers for user-editable structured resume details.
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _skillsController = TextEditingController();
  final _educationController = TextEditingController();
  final _projectsController = TextEditingController();
  final _experienceController = TextEditingController();
  final _internshipsController = TextEditingController();
  final _certificationsController = TextEditingController();
  final _jobDescriptionController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _skillsController.dispose();
    _educationController.dispose();
    _projectsController.dispose();
    _experienceController.dispose();
    _internshipsController.dispose();
    _certificationsController.dispose();
    _jobDescriptionController.dispose();
    super.dispose();
  }

  void _populateControllers(ParsedResumeData data) {
    _nameController.text = data.name;
    _emailController.text = data.email;
    _phoneController.text = data.phone;
    _skillsController.text = data.skills.join(', ');
    _educationController.text = data.education.join('\n');
    _projectsController.text = data.projects.join('\n');
    _experienceController.text = data.experience.join('\n');
    _internshipsController.text = data.internships.join('\n');
    _certificationsController.text = data.certifications.join('\n');
  }

  List<String> _splitLines(String text) {
    return text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  List<String> _splitSkills(String text) {
    return text
        .split(RegExp(r'[,;\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  ParsedResumeData _buildUpdatedResumeData() {
    final base = _parsedResume ?? ParsedResumeData(rawText: _extractedText);
    return base.copyWith(
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      skills: _splitSkills(_skillsController.text),
      education: _splitLines(_educationController.text),
      projects: _splitLines(_projectsController.text),
      experience: _splitLines(_experienceController.text),
      internships: _splitLines(_internshipsController.text),
      certifications: _splitLines(_certificationsController.text),
    );
  }

  void _saveEdits() {
    setState(() {
      _parsedResume = _buildUpdatedResumeData();
      _isEditing = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Extracted details updated.')),
    );
  }

  Future<PickedPdfFile?> _defaultPickPdf() => PdfFilePicker.pickPdf();

  Future<void> pickFile() async {
    setState(() {
      _isPicking = true;
      _errorMessage = null;
    });

    try {
      final picked = widget.pickPdfOverride != null
          ? await widget.pickPdfOverride!()
          : await _defaultPickPdf();

      if (picked == null) return;

      setState(() {
        _selectedFileName = picked.name;
      });

      final extraction = await _extractionService.extractFromBytes(
        fileName: picked.name,
        bytes: picked.bytes,
      );
      final parsed = ResumeParserService.parse(extraction.extractedText);

      if (!mounted) return;
      _populateControllers(parsed);
      setState(() {
        _fileInfo = extraction.fileInfo;
        _lastPdfBytes = picked.bytes;
        _extractedText = extraction.extractedText;
        _parsedResume = parsed;
        _isEditing = false;
      });
    } on PdfValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _fileInfo = null;
        _extractedText = '';
        _parsedResume = null;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fileInfo = null;
        _extractedText = '';
        _parsedResume = null;
        _errorMessage = 'Failed to parse PDF: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  Future<void> analyze() async {
    if (_extractedText.trim().isEmpty) {
      setState(() {
        _errorMessage = 'Please upload a valid PDF resume first.';
      });
      return;
    }

    final latestParsed = _isEditing ? _buildUpdatedResumeData() : _parsedResume;
    if (_isEditing) {
      setState(() {
        _parsedResume = latestParsed;
        _isEditing = false;
      });
    }

    setState(() {
      _isAnalyzing = true;
      _errorMessage = null;
    });

    try {
      final baseResult = await AIService.analyzeDetailed(
        _extractedText,
        fileName: _fileInfo?.fileName ?? _selectedFileName ?? 'Resume.pdf',
        parsedResume: latestParsed,
      );

      AiResumeAnalysis? aiAnalysis;
      String? aiErrorMessage;
      try {
        aiAnalysis = await _analyzerService.analyzeResume(
          resumeText: latestParsed?.toCombinedAnalysisText() ?? _extractedText,
          fileName: baseResult.fileName,
          jobDescription: _jobDescriptionController.text,
          parsedResume: latestParsed,
        );
      } on BackendAnalyzerException catch (e) {
        aiErrorMessage = e.message;
      } catch (e) {
        aiErrorMessage = 'AI analyzer failed: $e';
      }

      final result = baseResult.copyWith(
        aiAnalysis: aiAnalysis,
        aiErrorMessage: aiErrorMessage,
      );

      if (!mounted) return;
      context.read<StorageService?>()?.addAnalysis(result);

      final cloudRepo = context.read<CloudResumeRepository?>();
      if (cloudRepo != null &&
          cloudRepo.isCloudEnabled &&
          _fileInfo != null &&
          _lastPdfBytes != null) {
        final saved = await cloudRepo.saveUploadedResumeAndAnalysis(
          fileInfo: _fileInfo!,
          pdfBytes: _lastPdfBytes!,
          analysisResult: result,
          parsedResume: latestParsed,
        );
        if (!saved && mounted && cloudRepo.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cloud sync skipped: ${cloudRepo.errorMessage}')),
          );
        }
      }

      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(result: result),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Analysis failed: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBusy = _isPicking || _isAnalyzing;
    final parsed = _parsedResume;

    return Scaffold(
      appBar: AppBar(title: const Text('Resume Analysis')),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 940,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _UploadHeaderCard(
                fileInfo: _fileInfo,
                selectedFileName: _selectedFileName,
                isPicking: _isPicking,
                isAnalyzing: _isAnalyzing,
                canAnalyze: !isBusy && _extractedText.isNotEmpty,
                onPickFile: isBusy ? null : pickFile,
                onAnalyze: !isBusy && _extractedText.isNotEmpty ? analyze : null,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                AppErrorBanner(
                  message: _errorMessage!,
                  onDismiss: () => setState(() => _errorMessage = null),
                ),
              ],
              const SizedBox(height: 16),
              if (_isPicking)
                const AppLoadingIndicator(
                  message: 'Validating PDF and extracting structured resume details...',
                )
              else if (_isAnalyzing)
                const AppLoadingIndicator(
                  message: 'Analyzing skills and company compatibility...',
                )
              else if (parsed == null)
                AppEmptyState(
                  icon: Icons.description_outlined,
                  title: 'No Resume Loaded Yet',
                  description:
                      'Upload a text-based PDF resume (up to 10 MB) to extract contact details, education, skills, projects, experience, internships, and certifications.',
                  actionLabel: 'Choose PDF',
                  onAction: pickFile,
                )
              else ...[
                _StructuredResumeHeaderBar(
                  isEditing: _isEditing,
                  onToggleEdit: () {
                    if (_isEditing) {
                      _saveEdits();
                    } else {
                      _populateControllers(parsed);
                      setState(() => _isEditing = true);
                    }
                  },
                  onCancelEdit: _isEditing
                      ? () {
                          _populateControllers(parsed);
                          setState(() => _isEditing = false);
                        }
                      : null,
                ),
                const SizedBox(height: 12),
                if (_isEditing)
                  _EditResumeForm(
                    nameController: _nameController,
                    emailController: _emailController,
                    phoneController: _phoneController,
                    skillsController: _skillsController,
                    educationController: _educationController,
                    projectsController: _projectsController,
                    experienceController: _experienceController,
                    internshipsController: _internshipsController,
                    certificationsController: _certificationsController,
                    onSave: _saveEdits,
                  )
                else
                  _ParsedResumePreview(parsed: parsed),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () =>
                            setState(() => _showRawText = !_showRawText),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Raw Extracted PDF Text (${_extractedText.length} chars)',
                              style: theme.textTheme.titleMedium,
                            ),
                            Icon(
                              _showRawText
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                            ),
                          ],
                        ),
                      ),
                      if (_showRawText) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(maxHeight: 280),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: theme.dividerColor.withValues(alpha: 0.4),
                            ),
                          ),
                          child: SingleChildScrollView(
                            child: SelectableText(
                              _extractedText,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Target Job Description (Optional)',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Paste a job description to evaluate ATS keyword alignment.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      AppTextField(
                        controller: _jobDescriptionController,
                        label: 'Job Description',
                        hint: 'Optional: role responsibilities and required skills...',
                        prefixIcon: Icons.work_outline,
                        maxLines: 4,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                AppButton(
                  label: 'Continue to Analysis',
                  icon: Icons.arrow_forward_rounded,
                  fullWidth: true,
                  isLoading: _isAnalyzing,
                  onPressed: isBusy ? null : analyze,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _UploadHeaderCard extends StatelessWidget {
  final ResumeFileInfo? fileInfo;
  final String? selectedFileName;
  final bool isPicking;
  final bool isAnalyzing;
  final bool canAnalyze;
  final VoidCallback? onPickFile;
  final VoidCallback? onAnalyze;

  const _UploadHeaderCard({
    required this.fileInfo,
    required this.selectedFileName,
    required this.isPicking,
    required this.isAnalyzing,
    required this.canAnalyze,
    required this.onPickFile,
    required this.onAnalyze,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = fileInfo != null
        ? '${fileInfo!.fileName} • ${fileInfo!.formattedSize} • '
            '${fileInfo!.pageCount} ${fileInfo!.pageCount == 1 ? 'page' : 'pages'} • '
            '${fileInfo!.characterCount} chars'
        : (selectedFileName ?? 'No file selected (PDF only, max 10 MB)');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor:
                    theme.colorScheme.primary.withValues(alpha: 0.12),
                child: Icon(
                  Icons.picture_as_pdf_outlined,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload Your Resume (PDF)',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              AppButton(
                label: 'Upload PDF',
                icon: Icons.upload_file_outlined,
                isLoading: isPicking,
                onPressed: onPickFile,
              ),
              if (canAnalyze)
                AppButton(
                  label: 'Continue to Analysis',
                  icon: Icons.analytics_outlined,
                  variant: AppButtonVariant.tonal,
                  isLoading: isAnalyzing,
                  onPressed: onAnalyze,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StructuredResumeHeaderBar extends StatelessWidget {
  final bool isEditing;
  final VoidCallback onToggleEdit;
  final VoidCallback? onCancelEdit;

  const _StructuredResumeHeaderBar({
    required this.isEditing,
    required this.onToggleEdit,
    required this.onCancelEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            'Extracted Resume Preview',
            style: theme.textTheme.titleLarge,
          ),
        ),
        if (onCancelEdit != null) ...[
          TextButton(
            onPressed: onCancelEdit,
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
        ],
        AppButton(
          label: isEditing ? 'Save Changes' : 'Edit Details',
          icon: isEditing ? Icons.check : Icons.edit_outlined,
          variant: AppButtonVariant.outlined,
          onPressed: onToggleEdit,
        ),
      ],
    );
  }
}

class _ParsedResumePreview extends StatelessWidget {
  final ParsedResumeData parsed;

  const _ParsedResumePreview({required this.parsed});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Candidate Details', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              _InfoRow(
                icon: Icons.person_outline,
                label: 'Name',
                value: parsed.name,
              ),
              const SizedBox(height: 8),
              _InfoRow(
                icon: Icons.email_outlined,
                label: 'Email',
                value: parsed.email,
              ),
              const SizedBox(height: 8),
              _InfoRow(
                icon: Icons.phone_outlined,
                label: 'Phone',
                value: parsed.phone,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Skills', style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              if (parsed.skills.isEmpty)
                Text('Not detected — tap Edit Details to add skills.',
                    style: theme.textTheme.bodySmall)
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: parsed.skills
                      .map((skill) => Chip(label: Text(skill)))
                      .toList(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCols = constraints.maxWidth >= 720;
            final cards = [
              _SectionListCard(
                title: 'Education',
                icon: Icons.school_outlined,
                items: parsed.education,
              ),
              _SectionListCard(
                title: 'Experience',
                icon: Icons.work_outline,
                items: parsed.experience,
              ),
              _SectionListCard(
                title: 'Internships',
                icon: Icons.laptop_mac_outlined,
                items: parsed.internships,
              ),
              _SectionListCard(
                title: 'Projects',
                icon: Icons.folder_open_outlined,
                items: parsed.projects,
              ),
              _SectionListCard(
                title: 'Certifications',
                icon: Icons.workspace_premium_outlined,
                items: parsed.certifications,
              ),
            ];

            if (!twoCols) {
              return Column(
                children: [
                  for (final card in cards) ...[
                    card,
                    const SizedBox(height: 12),
                  ],
                ],
              );
            }

            final itemWidth = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: cards
                  .map((card) => SizedBox(width: itemWidth, child: card))
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        SizedBox(
          width: 72,
          child: Text(label, style: theme.textTheme.bodySmall),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? 'Not detected' : value,
            style: value.isEmpty
                ? theme.textTheme.bodySmall
                : theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class _SectionListCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<String> items;

  const _SectionListCard({
    required this.title,
    required this.icon,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(title, style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Text(
              'None detected — tap Edit Details to add.',
              style: theme.textTheme.bodySmall,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: items
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• '),
                          Expanded(
                            child: Text(entry, style: theme.textTheme.bodyMedium),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _EditResumeForm extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController skillsController;
  final TextEditingController educationController;
  final TextEditingController projectsController;
  final TextEditingController experienceController;
  final TextEditingController internshipsController;
  final TextEditingController certificationsController;
  final VoidCallback onSave;

  const _EditResumeForm({
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.skillsController,
    required this.educationController,
    required this.projectsController,
    required this.experienceController,
    required this.internshipsController,
    required this.certificationsController,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: nameController,
            label: 'Name',
            prefixIcon: Icons.person_outline,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: emailController,
            label: 'Email',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: phoneController,
            label: 'Phone',
            prefixIcon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: skillsController,
            label: 'Skills (comma-separated)',
            prefixIcon: Icons.code_outlined,
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: educationController,
            label: 'Education (one entry per line)',
            prefixIcon: Icons.school_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: experienceController,
            label: 'Experience (one entry per line)',
            prefixIcon: Icons.work_outline,
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: internshipsController,
            label: 'Internships (one entry per line)',
            prefixIcon: Icons.laptop_mac_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: projectsController,
            label: 'Projects (one entry per line)',
            prefixIcon: Icons.folder_open_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: certificationsController,
            label: 'Certifications (one entry per line)',
            prefixIcon: Icons.workspace_premium_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Save Corrections',
            icon: Icons.save_outlined,
            fullWidth: true,
            onPressed: onSave,
          ),
        ],
      ),
    );
  }
}
