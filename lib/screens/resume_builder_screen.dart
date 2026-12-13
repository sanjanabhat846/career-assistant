import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/job_match_analysis.dart';
import '../models/parsed_resume.dart';
import '../models/resume_builder.dart';
import '../repositories/auth_repository.dart';
import '../repositories/cloud_resume_repository.dart';
import '../services/resume_downloader.dart';
import '../services/resume_pdf_exporter.dart';
import '../services/storage_service.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/resume_preview_widget.dart';

/// Optional callback override for downloading PDF bytes (primarily for testing).
typedef PdfDownloadCallback = Future<String> Function(
  String fileName,
  Uint8List bytes,
);

/// Phase 9 Professional Resume Builder with multiple templates, section
/// reordering, live preview, multiple versions, and A4 PDF export.
class ResumeBuilderScreen extends StatefulWidget {
  final ParsedResumeData? initialImportedResume;
  final String? initialTargetRole;
  final ResumePdfExporter? pdfExporter;
  final PdfDownloadCallback? downloadOverride;

  const ResumeBuilderScreen({
    super.key,
    this.initialImportedResume,
    this.initialTargetRole,
    this.pdfExporter,
    this.downloadOverride,
  });

  @override
  State<ResumeBuilderScreen> createState() => _ResumeBuilderScreenState();
}

class _ResumeBuilderScreenState extends State<ResumeBuilderScreen> {
  late final ResumePdfExporter _pdfExporter =
      widget.pdfExporter ?? ResumePdfExporter();

  final _versionNameController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _summaryController = TextEditingController();

  final Map<ResumeSectionType, TextEditingController> _sectionControllers = {
    for (final s in ResumeSectionType.values) s: TextEditingController(),
  };

  late ResumeDocumentVersion _draft;
  bool _initialized = false;
  bool _isExporting = false;
  bool _showMobilePreview = false;

  @override
  void dispose() {
    _versionNameController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _summaryController.dispose();
    for (final c in _sectionControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final storage = context.read<StorageService?>();
    final profile = context.read<AuthProvider?>()?.profile;
    final defaultRole = widget.initialTargetRole ??
        (profile?.targetRole.trim().isNotEmpty == true
            ? profile!.targetRole.trim()
            : JobRoleConstants.supportedRoles.first);

    if (widget.initialImportedResume != null) {
      _draft = ResumeDocumentVersion.fromParsedResume(
        id: 'ver_${DateTime.now().millisecondsSinceEpoch}',
        versionName: 'Tailored - $defaultRole',
        targetRole: defaultRole,
        parsed: widget.initialImportedResume!,
        location: profile?.country ?? '',
      );
      storage?.saveResumeVersion(_draft, notify: false);
    } else if (storage != null && storage.resumeVersions.isNotEmpty) {
      _draft = storage.resumeVersions.first;
    } else {
      final latestParsed =
          storage?.savedImprovedParsed ?? storage?.latestAnalysis?.parsedResume;
      if (latestParsed != null) {
        _draft = ResumeDocumentVersion.fromParsedResume(
          id: 'ver_${DateTime.now().millisecondsSinceEpoch}',
          versionName: 'Version 1 ($defaultRole)',
          targetRole: defaultRole,
          parsed: latestParsed,
          location: profile?.country ?? '',
        );
      } else {
        _draft = ResumeDocumentVersion(
          id: 'ver_${DateTime.now().millisecondsSinceEpoch}',
          versionName: 'Version 1 ($defaultRole)',
          targetRole: defaultRole,
          fullName: profile?.name ?? '',
          email: profile?.email ?? '',
          phone: profile?.phone ?? '',
          location: profile?.country ?? '',
          summary: '',
          updatedAt: DateTime.now(),
        );
      }
      storage?.saveResumeVersion(_draft, notify: false);
    }
    _hydrateControllers(_draft);
  }

  void _hydrateControllers(ResumeDocumentVersion version) {
    _versionNameController.text = version.versionName;
    _fullNameController.text = version.fullName;
    _emailController.text = version.email;
    _phoneController.text = version.phone;
    _locationController.text = version.location;
    _summaryController.text = version.summary;
    _sectionControllers[ResumeSectionType.skills]!.text =
        version.skills.join(', ');
    _sectionControllers[ResumeSectionType.education]!.text =
        version.education.join('\n');
    _sectionControllers[ResumeSectionType.experience]!.text =
        version.experience.join('\n');
    _sectionControllers[ResumeSectionType.projects]!.text =
        version.projects.join('\n');
    _sectionControllers[ResumeSectionType.certifications]!.text =
        version.certifications.join('\n');
  }

  List<String> _splitLines(String raw) => raw
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  List<String> _splitSkills(String raw) => raw
      .split(RegExp(r'[,;\n]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  void _syncDraftFromControllers() {
    setState(() {
      _draft = _draft.copyWith(
        versionName: _versionNameController.text.trim().isEmpty
            ? _draft.versionName
            : _versionNameController.text.trim(),
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        location: _locationController.text.trim(),
        summary: _summaryController.text.trim(),
        skills: _splitSkills(
          _sectionControllers[ResumeSectionType.skills]!.text,
        ),
        education: _splitLines(
          _sectionControllers[ResumeSectionType.education]!.text,
        ),
        experience: _splitLines(
          _sectionControllers[ResumeSectionType.experience]!.text,
        ),
        projects: _splitLines(
          _sectionControllers[ResumeSectionType.projects]!.text,
        ),
        certifications: _splitLines(
          _sectionControllers[ResumeSectionType.certifications]!.text,
        ),
        updatedAt: DateTime.now(),
      );
    });
  }

  void _saveCurrentVersion() {
    _syncDraftFromControllers();
    context.read<StorageService?>()?.saveResumeVersion(_draft);
    context.read<CloudResumeRepository?>()?.saveBuilderVersion(_draft);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved "${_draft.versionName}".')),
    );
  }

  Future<void> _createNewVersion() async {
    final result = await showDialog<({String name, String role})>(
      context: context,
      builder: (_) => _NewVersionDialog(initialRole: _draft.targetRole),
    );

    if (result == null || !mounted) return;

    _syncDraftFromControllers();
    final storage = context.read<StorageService?>();
    storage?.saveResumeVersion(_draft);

    final nextVersion = _draft.copyWith(
      id: 'ver_${DateTime.now().millisecondsSinceEpoch}',
      versionName:
          result.name.isEmpty ? 'Version - ${result.role}' : result.name,
      targetRole: result.role,
      updatedAt: DateTime.now(),
    );
    storage?.saveResumeVersion(nextVersion);
    setState(() => _draft = nextVersion);
    _hydrateControllers(nextVersion);
  }

  void _moveSection(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _draft.sectionOrder.length) return;
    final nextOrder = List<ResumeSectionType>.from(_draft.sectionOrder);
    final item = nextOrder.removeAt(index);
    nextOrder.insert(target, item);
    setState(() {
      _draft = _draft.copyWith(sectionOrder: nextOrder);
    });
  }

  Future<void> _exportAndDownloadA4Pdf() async {
    _syncDraftFromControllers();
    context.read<StorageService?>()?.saveResumeVersion(_draft);

    setState(() => _isExporting = true);
    try {
      final bytes = await _pdfExporter.generateA4Pdf(_draft);
      final safeBase = _draft.versionName
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final fileName = '${safeBase.isEmpty ? 'resume' : safeBase}_a4.pdf';

      final savedLocation = widget.downloadOverride != null
          ? await widget.downloadOverride!(fileName, bytes)
          : await ResumeDownloader.savePdf(fileName: fileName, bytes: bytes);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('A4 PDF exported: $savedLocation')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF export failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final storage = context.watch<StorageService?>();
    final versions = storage?.resumeVersions ?? [_draft];
    final activeId = versions.any((v) => v.id == _draft.id)
        ? _draft.id
        : versions.first.id;
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Resume Builder'),
        actions: [
          TextButton.icon(
            onPressed: _createNewVersion,
            icon: const Icon(Icons.add),
            label: const Text('New Version'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 1240,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _VersionAndTemplateToolbar(
                versions: versions,
                activeId: activeId,
                selectedTemplate: _draft.templateId,
                selectedRole: JobRoleConstants.supportedRoles
                        .contains(_draft.targetRole)
                    ? _draft.targetRole
                    : JobRoleConstants.supportedRoles.first,
                onSelectVersion: (id) {
                  if (id == null) return;
                  final found = versions.firstWhere((v) => v.id == id);
                  setState(() => _draft = found);
                  _hydrateControllers(found);
                },
                onSelectTemplate: (tpl) {
                  setState(() => _draft = _draft.copyWith(templateId: tpl));
                },
                onSelectRole: (role) {
                  if (role != null) {
                    setState(() => _draft = _draft.copyWith(targetRole: role));
                  }
                },
                onSaveVersion: _saveCurrentVersion,
                onDownloadPdf: _isExporting ? null : _exportAndDownloadA4Pdf,
                isExporting: _isExporting,
              ),
              const SizedBox(height: 16),
              if (!isWide) ...[
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Editor'),
                      icon: Icon(Icons.edit_outlined),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Live Preview'),
                      icon: Icon(Icons.visibility_outlined),
                    ),
                  ],
                  selected: {_showMobilePreview},
                  onSelectionChanged: (s) {
                    _syncDraftFromControllers();
                    setState(() => _showMobilePreview = s.first);
                  },
                ),
                const SizedBox(height: 16),
                if (_showMobilePreview)
                  ResumePreviewWidget(version: _draft)
                else
                  _buildEditorColumn(),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: _buildEditorColumn()),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Live Preview (A4 Layout)',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          ResumePreviewWidget(version: _draft),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditorColumn() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Version & Candidate Info',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              AppTextField(
                controller: _versionNameController,
                label: 'Resume Version Name',
                onChanged: (_) => _syncDraftFromControllers(),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _fullNameController,
                label: 'Full Name',
                onChanged: (_) => _syncDraftFromControllers(),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _emailController,
                label: 'Email',
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) => _syncDraftFromControllers(),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _phoneController,
                label: 'Phone',
                keyboardType: TextInputType.phone,
                onChanged: (_) => _syncDraftFromControllers(),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _locationController,
                label: 'Location',
                onChanged: (_) => _syncDraftFromControllers(),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _summaryController,
                label: 'Professional Summary',
                maxLines: 3,
                onChanged: (_) => _syncDraftFromControllers(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Sections (Use arrows to reorder)',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < _draft.sectionOrder.length; i++) ...[
          _EditableSectionCard(
            section: _draft.sectionOrder[i],
            controller: _sectionControllers[_draft.sectionOrder[i]]!,
            canMoveUp: i > 0,
            canMoveDown: i < _draft.sectionOrder.length - 1,
            onMoveUp: () => _moveSection(i, -1),
            onMoveDown: () => _moveSection(i, 1),
            onChanged: (_) => _syncDraftFromControllers(),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _VersionAndTemplateToolbar extends StatelessWidget {
  final List<ResumeDocumentVersion> versions;
  final String activeId;
  final ResumeTemplateId selectedTemplate;
  final String selectedRole;
  final ValueChanged<String?> onSelectVersion;
  final ValueChanged<ResumeTemplateId> onSelectTemplate;
  final ValueChanged<String?> onSelectRole;
  final VoidCallback onSaveVersion;
  final VoidCallback? onDownloadPdf;
  final bool isExporting;

  const _VersionAndTemplateToolbar({
    required this.versions,
    required this.activeId,
    required this.selectedTemplate,
    required this.selectedRole,
    required this.onSelectVersion,
    required this.onSelectTemplate,
    required this.onSelectRole,
    required this.onSaveVersion,
    required this.onDownloadPdf,
    required this.isExporting,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 720;
              final versionField = AppDropdownField<String>(
                value: activeId,
                label: 'Active Resume Version',
                prefixIcon: Icons.layers_outlined,
                items: versions.map((v) => v.id).toList(),
                itemLabel: (id) =>
                    versions.firstWhere((v) => v.id == id).versionName,
                onChanged: onSelectVersion,
              );
              final roleField = AppDropdownField<String>(
                value: selectedRole,
                label: 'Target Role',
                prefixIcon: Icons.badge_outlined,
                items: JobRoleConstants.supportedRoles,
                itemLabel: (r) => r,
                onChanged: onSelectRole,
              );

              if (wide) {
                return Row(
                  children: [
                    Expanded(child: versionField),
                    const SizedBox(width: 12),
                    Expanded(child: roleField),
                  ],
                );
              }
              return Column(
                children: [
                  versionField,
                  const SizedBox(height: 12),
                  roleField,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Template:', style: Theme.of(context).textTheme.bodySmall),
              for (final tpl in ResumeTemplateId.values)
                ChoiceChip(
                  label: Text(tpl.label),
                  selected: selectedTemplate == tpl,
                  onSelected: (_) => onSelectTemplate(tpl),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              AppButton(
                label: 'Save Version',
                icon: Icons.save_outlined,
                variant: AppButtonVariant.tonal,
                onPressed: onSaveVersion,
              ),
              AppButton(
                label: 'Download A4 PDF',
                icon: Icons.download_outlined,
                isLoading: isExporting,
                onPressed: onDownloadPdf,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditableSectionCard extends StatelessWidget {
  final ResumeSectionType section;
  final TextEditingController controller;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final ValueChanged<String> onChanged;

  const _EditableSectionCard({
    required this.section,
    required this.controller,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSkills = section == ResumeSectionType.skills;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(section.title, style: theme.textTheme.titleMedium),
              ),
              IconButton(
                tooltip: 'Move ${section.title} up',
                onPressed: canMoveUp ? onMoveUp : null,
                icon: const Icon(Icons.arrow_upward, size: 18),
              ),
              IconButton(
                tooltip: 'Move ${section.title} down',
                onPressed: canMoveDown ? onMoveDown : null,
                icon: const Icon(Icons.arrow_downward, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AppTextField(
            controller: controller,
            label: isSkills
                ? 'Skills (comma-separated)'
                : '${section.title} (one entry per line)',
            maxLines: isSkills ? 2 : 4,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _NewVersionDialog extends StatefulWidget {
  final String initialRole;

  const _NewVersionDialog({required this.initialRole});

  @override
  State<_NewVersionDialog> createState() => _NewVersionDialogState();
}

class _NewVersionDialogState extends State<_NewVersionDialog> {
  final _nameController = TextEditingController();
  late String _role =
      JobRoleConstants.supportedRoles.contains(widget.initialRole)
          ? widget.initialRole
          : JobRoleConstants.supportedRoles.first;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Resume Version'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: _nameController,
                label: 'Version Name',
                hint: 'e.g. AI Engineer - Summer 2026',
              ),
              const SizedBox(height: 12),
              AppDropdownField<String>(
                value: _role,
                label: 'Target Role',
                items: JobRoleConstants.supportedRoles,
                itemLabel: (r) => r,
                onChanged: (val) {
                  if (val != null) setState(() => _role = val);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop((
            name: _nameController.text.trim(),
            role: _role,
          )),
          child: const Text('Create'),
        ),
      ],
    );
  }
}
