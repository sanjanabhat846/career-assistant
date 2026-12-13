/// Metadata about an uploaded PDF resume file.
class ResumeFileInfo {
  final String fileName;
  final int sizeBytes;
  final int pageCount;
  final int characterCount;

  const ResumeFileInfo({
    required this.fileName,
    required this.sizeBytes,
    required this.pageCount,
    required this.characterCount,
  });

  /// Human-readable file size (e.g. `420 B`, `124.5 KB`, `2.15 MB`).
  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// Structured information extracted from a resume PDF.
class ParsedResumeData {
  final String name;
  final String email;
  final String phone;
  final List<String> education;
  final List<String> skills;
  final List<String> projects;
  final List<String> experience;
  final List<String> internships;
  final List<String> certifications;
  final String rawText;

  const ParsedResumeData({
    this.name = '',
    this.email = '',
    this.phone = '',
    this.education = const [],
    this.skills = const [],
    this.projects = const [],
    this.experience = const [],
    this.internships = const [],
    this.certifications = const [],
    this.rawText = '',
  });

  ParsedResumeData copyWith({
    String? name,
    String? email,
    String? phone,
    List<String>? education,
    List<String>? skills,
    List<String>? projects,
    List<String>? experience,
    List<String>? internships,
    List<String>? certifications,
    String? rawText,
  }) {
    return ParsedResumeData(
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      education: education ?? this.education,
      skills: skills ?? this.skills,
      projects: projects ?? this.projects,
      experience: experience ?? this.experience,
      internships: internships ?? this.internships,
      certifications: certifications ?? this.certifications,
      rawText: rawText ?? this.rawText,
    );
  }

  /// Combines structured user-corrected fields with raw text for analysis.
  String toCombinedAnalysisText() {
    final buffer = StringBuffer();
    if (name.isNotEmpty) buffer.writeln('Name: $name');
    if (email.isNotEmpty) buffer.writeln('Email: $email');
    if (phone.isNotEmpty) buffer.writeln('Phone: $phone');
    if (skills.isNotEmpty) buffer.writeln('Skills: ${skills.join(', ')}');
    if (education.isNotEmpty) {
      buffer.writeln('Education: ${education.join(' | ')}');
    }
    if (experience.isNotEmpty) {
      buffer.writeln('Experience: ${experience.join(' | ')}');
    }
    if (internships.isNotEmpty) {
      buffer.writeln('Internships: ${internships.join(' | ')}');
    }
    if (projects.isNotEmpty) {
      buffer.writeln('Projects: ${projects.join(' | ')}');
    }
    if (certifications.isNotEmpty) {
      buffer.writeln('Certifications: ${certifications.join(' | ')}');
    }
    if (rawText.trim().isNotEmpty) {
      buffer.writeln();
      buffer.writeln(rawText.trim());
    }
    return buffer.toString().trim();
  }
}
