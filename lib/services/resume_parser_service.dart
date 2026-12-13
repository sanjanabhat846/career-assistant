import '../models/parsed_resume.dart';
import 'ai_service.dart';

enum _ResumeSection {
  header,
  education,
  skills,
  projects,
  experience,
  internships,
  certifications,
  other,
}

/// Parses raw PDF text into structured [ParsedResumeData] fields.
class ResumeParserService {
  ResumeParserService._();

  static final RegExp _emailRegex = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );

  static final RegExp _phoneRegex = RegExp(
    r'(?:\+?\d{1,3}[\s.-]?)?(?:\(\d{2,4}\)[\s.-]?|\d{2,4}[\s.-]?)\d{3,5}[\s.-]?\d{3,5}',
  );

  static final Map<_ResumeSection, List<String>> _headingAliases = {
    _ResumeSection.education: [
      'education',
      'academic background',
      'academic qualifications',
      'qualifications',
    ],
    _ResumeSection.skills: [
      'skills',
      'technical skills',
      'core competencies',
      'technologies',
      'tech stack',
      'key skills',
    ],
    _ResumeSection.projects: [
      'projects',
      'key projects',
      'academic projects',
      'personal projects',
      'notable projects',
    ],
    _ResumeSection.experience: [
      'experience',
      'work experience',
      'professional experience',
      'employment',
      'employment history',
      'work history',
    ],
    _ResumeSection.internships: [
      'internships',
      'internship',
      'internship experience',
      'industrial training',
    ],
    _ResumeSection.certifications: [
      'certifications',
      'certificates',
      'licenses & certifications',
      'licenses and certifications',
      'courses & certifications',
    ],
    _ResumeSection.other: [
      'summary',
      'objective',
      'profile',
      'about',
      'achievements',
      'awards',
      'interests',
      'hobbies',
      'languages',
      'references',
    ],
  };

  /// Parses raw resume [text] into structured fields.
  static ParsedResumeData parse(String text) {
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    final sections = _splitSections(lines);
    final email = _extractEmail(normalized);
    final phone = _extractPhone(normalized);
    final name = _extractName(
      sections[_ResumeSection.header] ?? lines,
      email: email,
      phone: phone,
    );

    final education =
        _parseEntries(sections[_ResumeSection.education] ?? const []);
    final projects =
        _parseEntries(sections[_ResumeSection.projects] ?? const []);
    final experience =
        _parseEntries(sections[_ResumeSection.experience] ?? const []);
    final internships =
        _parseEntries(sections[_ResumeSection.internships] ?? const []);
    final certifications =
        _parseEntries(sections[_ResumeSection.certifications] ?? const []);
    final skills = _extractSkills(
      sections[_ResumeSection.skills] ?? const [],
      normalized,
    );

    return ParsedResumeData(
      name: name,
      email: email,
      phone: phone,
      education: education,
      skills: skills,
      projects: projects,
      experience: experience,
      internships: internships,
      certifications: certifications,
      rawText: text.trim(),
    );
  }

  static Map<_ResumeSection, List<String>> _splitSections(List<String> lines) {
    final map = <_ResumeSection, List<String>>{
      for (final section in _ResumeSection.values) section: <String>[],
    };

    var current = _ResumeSection.header;
    for (final line in lines) {
      final detected = _detectHeading(line);
      if (detected != null) {
        current = detected.section;
        if (detected.inlineRemainder.isNotEmpty) {
          map[current]!.add(detected.inlineRemainder);
        }
        continue;
      }
      map[current]!.add(line);
    }
    return map;
  }

  static ({_ResumeSection section, String inlineRemainder})? _detectHeading(
    String line,
  ) {
    final cleaned = line
        .replaceAll(RegExp(r'^[\-\*\•\d.\s]+'), '')
        .trim();
    final colonIndex = cleaned.indexOf(':');
    final candidateRaw =
        colonIndex > 0 ? cleaned.substring(0, colonIndex).trim() : cleaned;
    final remainder =
        colonIndex > 0 ? cleaned.substring(colonIndex + 1).trim() : '';

    final normalizedCandidate = candidateRaw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z&\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (normalizedCandidate.isEmpty || normalizedCandidate.split(' ').length > 4) {
      return null;
    }

    for (final entry in _headingAliases.entries) {
      if (entry.value.contains(normalizedCandidate)) {
        return (section: entry.key, inlineRemainder: remainder);
      }
    }
    return null;
  }

  static String _extractEmail(String text) {
    return _emailRegex.firstMatch(text)?.group(0) ?? '';
  }

  static String _extractPhone(String text) {
    for (final match in _phoneRegex.allMatches(text)) {
      final candidate = match.group(0)?.trim() ?? '';
      final digits = candidate.replaceAll(RegExp(r'\D'), '');
      // Avoid matching year ranges like 2021-2025 (8 digits) unless >= 10 digits.
      if (digits.length >= 10 && digits.length <= 15) {
        return candidate;
      }
    }
    return '';
  }

  static String _extractName(
    List<String> headerLines, {
    required String email,
    required String phone,
  }) {
    for (final raw in headerLines) {
      var line = raw.trim();
      final lower = line.toLowerCase();
      if (lower.startsWith('name:')) {
        final after = line.substring(5).trim();
        if (after.isNotEmpty) return after;
      }
      if (lower == 'resume' ||
          lower == 'curriculum vitae' ||
          lower == 'cv') {
        continue;
      }
      if (email.isNotEmpty && line.contains(email)) {
        line = line.replaceAll(email, '').trim();
      }
      if (phone.isNotEmpty && line.contains(phone)) {
        line = line.replaceAll(phone, '').trim();
      }
      line = line.replaceAll(RegExp(r'^[\|\-\•,\s]+|[\|\-\•,\s]+$'), '').trim();

      if (line.isEmpty ||
          line.contains('@') ||
          line.contains('http') ||
          line.contains('linkedin.com') ||
          line.contains('github.com')) {
        continue;
      }
      if (RegExp(r'\d').hasMatch(line)) continue;

      final words = line.split(RegExp(r'\s+'));
      if (words.isNotEmpty && words.length <= 5) {
        return line;
      }
    }
    return '';
  }

  static List<String> _parseEntries(List<String> lines) {
    final entries = <String>[];
    for (final raw in lines) {
      final cleaned = raw
          .replaceFirst(RegExp(r'^[\•\-\*\u2022\u25CF]+\s*'), '')
          .replaceFirst(RegExp(r'^\d+[.)]\s*'), '')
          .trim();
      if (cleaned.isNotEmpty && !entries.contains(cleaned)) {
        entries.add(cleaned);
      }
    }
    return entries;
  }

  static List<String> _extractSkills(
    List<String> skillLines,
    String fullText,
  ) {
    final skills = <String>[];
    final seenLower = <String>{};

    void addSkill(String raw) {
      final cleaned = raw
          .replaceFirst(RegExp(r'^[\•\-\*\u2022]+\s*'), '')
          .replaceAll(RegExp(r'^[^A-Za-z0-9+#.]+|[^A-Za-z0-9+#.]+$'), '')
          .trim();
      if (cleaned.isEmpty || cleaned.length > 40) return;
      final lower = cleaned.toLowerCase();
      if (seenLower.add(lower)) {
        skills.add(cleaned);
      }
    }

    for (final line in skillLines) {
      // Strip optional sub-category label like "Languages: Python, Java"
      final colonIdx = line.indexOf(':');
      final content = colonIdx > 0 && colonIdx < 24
          ? line.substring(colonIdx + 1)
          : line;
      final tokens = content.split(RegExp(r'[,|•/;]+'));
      for (final token in tokens) {
        addSkill(token);
      }
    }

    // Ensure any tracked AIService skills mentioned anywhere in the resume are included.
    final lowerFull = fullText.toLowerCase();
    for (final known in AIService.knownSkills) {
      if (lowerFull.contains(known) && seenLower.add(known)) {
        skills.add(known);
      }
    }

    return skills;
  }
}
