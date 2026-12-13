import 'package:flutter/material.dart';
import 'parsed_resume.dart';

/// Available professional resume visual templates.
enum ResumeTemplateId {
  classic(
    label: 'Classic',
    description: 'Traditional single-column layout with crisp dividers.',
    accentColor: Color(0xFF1E3A8A),
  ),
  modern(
    label: 'Modern',
    description: 'Bold colored header banner with modern section badges.',
    accentColor: Color(0xFF2563EB),
  ),
  minimalist(
    label: 'Minimalist',
    description: 'Clean, compact typography with subtle purple accents.',
    accentColor: Color(0xFF7C3AED),
  );

  final String label;
  final String description;
  final Color accentColor;

  const ResumeTemplateId({
    required this.label,
    required this.description,
    required this.accentColor,
  });
}

/// Reorderable resume body sections.
enum ResumeSectionType {
  education('Education'),
  skills('Skills'),
  experience('Experience'),
  projects('Projects'),
  certifications('Certifications');

  final String title;
  const ResumeSectionType(this.title);
}

/// A saved, editable, role-specific resume version in the Resume Builder.
class ResumeDocumentVersion {
  final String id;
  final String versionName;
  final String targetRole;
  final ResumeTemplateId templateId;
  final String fullName;
  final String email;
  final String phone;
  final String location;
  final String summary;
  final List<String> skills;
  final List<String> education;
  final List<String> experience;
  final List<String> projects;
  final List<String> certifications;
  final List<ResumeSectionType> sectionOrder;
  final DateTime updatedAt;

  const ResumeDocumentVersion({
    required this.id,
    required this.versionName,
    required this.targetRole,
    this.templateId = ResumeTemplateId.modern,
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.location = '',
    this.summary = '',
    this.skills = const [],
    this.education = const [],
    this.experience = const [],
    this.projects = const [],
    this.certifications = const [],
    this.sectionOrder = const [
      ResumeSectionType.education,
      ResumeSectionType.skills,
      ResumeSectionType.experience,
      ResumeSectionType.projects,
      ResumeSectionType.certifications,
    ],
    required this.updatedAt,
  });

  /// Returns entries for a given [ResumeSectionType].
  List<String> itemsFor(ResumeSectionType type) {
    return switch (type) {
      ResumeSectionType.education => education,
      ResumeSectionType.skills => skills,
      ResumeSectionType.experience => experience,
      ResumeSectionType.projects => projects,
      ResumeSectionType.certifications => certifications,
    };
  }

  /// Creates a new builder version copied from an uploaded [ParsedResumeData]
  /// without ever modifying the original uploaded resume.
  factory ResumeDocumentVersion.fromParsedResume({
    required String id,
    required String versionName,
    required String targetRole,
    required ParsedResumeData parsed,
    String location = '',
    String summary = '',
    ResumeTemplateId templateId = ResumeTemplateId.modern,
  }) {
    return ResumeDocumentVersion(
      id: id,
      versionName: versionName,
      targetRole: targetRole,
      templateId: templateId,
      fullName: parsed.name,
      email: parsed.email,
      phone: parsed.phone,
      location: location,
      summary: summary,
      skills: List<String>.from(parsed.skills),
      education: List<String>.from(parsed.education),
      experience: List<String>.from([...parsed.experience, ...parsed.internships]),
      projects: List<String>.from(parsed.projects),
      certifications: List<String>.from(parsed.certifications),
      updatedAt: DateTime.now(),
    );
  }

  ResumeDocumentVersion copyWith({
    String? id,
    String? versionName,
    String? targetRole,
    ResumeTemplateId? templateId,
    String? fullName,
    String? email,
    String? phone,
    String? location,
    String? summary,
    List<String>? skills,
    List<String>? education,
    List<String>? experience,
    List<String>? projects,
    List<String>? certifications,
    List<ResumeSectionType>? sectionOrder,
    DateTime? updatedAt,
  }) {
    return ResumeDocumentVersion(
      id: id ?? this.id,
      versionName: versionName ?? this.versionName,
      targetRole: targetRole ?? this.targetRole,
      templateId: templateId ?? this.templateId,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      location: location ?? this.location,
      summary: summary ?? this.summary,
      skills: skills ?? this.skills,
      education: education ?? this.education,
      experience: experience ?? this.experience,
      projects: projects ?? this.projects,
      certifications: certifications ?? this.certifications,
      sectionOrder: sectionOrder ?? this.sectionOrder,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
