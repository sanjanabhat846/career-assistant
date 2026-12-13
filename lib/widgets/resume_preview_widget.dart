import 'package:flutter/material.dart';
import '../models/resume_builder.dart';

/// Live A4-inspired paper preview of a [ResumeDocumentVersion].
class ResumePreviewWidget extends StatelessWidget {
  final ResumeDocumentVersion version;

  const ResumePreviewWidget({super.key, required this.version});

  @override
  Widget build(BuildContext context) {
    final accent = version.templateId.accentColor;
    final displayName = version.fullName.trim().isEmpty
        ? 'Your Name'
        : version.fullName.trim();
    final contacts = [
      if (version.email.trim().isNotEmpty) version.email.trim(),
      if (version.phone.trim().isNotEmpty) version.phone.trim(),
      if (version.location.trim().isNotEmpty) version.location.trim(),
    ].join('  •  ');

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: DefaultTextStyle(
        style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(
              accent: accent,
              displayName: displayName,
              contacts: contacts,
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (version.summary.trim().isNotEmpty) ...[
                    _SectionHeading(
                      title: 'Professional Summary',
                      templateId: version.templateId,
                      accent: accent,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      version.summary.trim(),
                      style: const TextStyle(
                        color: Color(0xFF1E293B),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  for (final section in version.sectionOrder) ...[
                    if (version.itemsFor(section).isNotEmpty) ...[
                      _SectionHeading(
                        title: section.title,
                        templateId: version.templateId,
                        accent: accent,
                      ),
                      const SizedBox(height: 6),
                      if (section == ResumeSectionType.skills)
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: version
                              .itemsFor(section)
                              .map(
                                (skill) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    skill,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        )
                      else
                        for (final item in version.itemsFor(section))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('• ', style: TextStyle(color: accent)),
                                Expanded(
                                  child: Text(
                                    item,
                                    style: const TextStyle(
                                      color: Color(0xFF1E293B),
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      const SizedBox(height: 14),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({
    required Color accent,
    required String displayName,
    required String contacts,
  }) {
    if (version.templateId == ResumeTemplateId.modern) {
      return Container(
        color: accent,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              displayName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (version.targetRole.trim().isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                version.targetRole.trim(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (contacts.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                contacts,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.88),
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            displayName,
            style: TextStyle(
              color: version.templateId == ResumeTemplateId.classic
                  ? const Color(0xFF0F172A)
                  : accent,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (version.targetRole.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              version.targetRole.trim(),
              style: TextStyle(
                color: accent,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (contacts.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              contacts,
              style: const TextStyle(color: Color(0xFF475569), fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          Divider(
            color: accent,
            thickness: version.templateId == ResumeTemplateId.classic ? 1.5 : 0.8,
            height: 1,
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final ResumeTemplateId templateId;
  final Color accent;

  const _SectionHeading({
    required this.title,
    required this.templateId,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final label = templateId == ResumeTemplateId.classic
        ? title.toUpperCase()
        : title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: accent,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: templateId == ResumeTemplateId.classic ? 0.6 : 0,
          ),
        ),
        if (templateId != ResumeTemplateId.minimalist) ...[
          const SizedBox(height: 3),
          Divider(color: accent.withValues(alpha: 0.45), height: 1),
        ],
      ],
    );
  }
}
