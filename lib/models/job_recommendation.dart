/// Single job recommendation or sample career-portal reference entry.
class JobListingItem {
  final String id;
  final String title;
  final String company;
  final String location;
  final String experienceLevel;
  final String experienceBucket;
  final List<String> requiredSkills;
  final int compatibilityPercentage;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final String applyUrl;
  final String applyLinkLabel;
  final bool isSample;
  final String source;

  const JobListingItem({
    required this.id,
    required this.title,
    required this.company,
    required this.location,
    required this.experienceLevel,
    required this.experienceBucket,
    required this.requiredSkills,
    required this.compatibilityPercentage,
    required this.matchedSkills,
    required this.missingSkills,
    required this.applyUrl,
    required this.applyLinkLabel,
    required this.isSample,
    required this.source,
  });

  factory JobListingItem.fromJson(Map<String, dynamic> json) {
    List<String> readStrings(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    final rawPct = json['compatibility_percentage'];
    if (rawPct is! num) {
      throw const FormatException('Missing compatibility_percentage.');
    }

    return JobListingItem(
      id: (json['id'] as String?)?.trim() ?? '',
      title: (json['title'] as String?)?.trim() ?? '',
      company: (json['company'] as String?)?.trim() ?? '',
      location: (json['location'] as String?)?.trim() ?? '',
      experienceLevel: (json['experience_level'] as String?)?.trim() ?? '',
      experienceBucket: (json['experience_bucket'] as String?)?.trim() ?? 'mid',
      requiredSkills: readStrings('required_skills'),
      compatibilityPercentage: rawPct.round().clamp(0, 100),
      matchedSkills: readStrings('matched_skills'),
      missingSkills: readStrings('missing_skills'),
      applyUrl: (json['apply_url'] as String?)?.trim() ?? '',
      applyLinkLabel:
          (json['apply_link_label'] as String?)?.trim() ?? 'View Listing',
      isSample: (json['is_sample'] as bool?) ?? true,
      source: (json['source'] as String?)?.trim() ?? 'sample_reference',
    );
  }
}

/// Response payload from `/api/v1/job-recommendations`.
class JobRecommendationsResult {
  final List<JobListingItem> jobs;
  final bool usingSampleData;
  final String dataNotice;
  final Map<String, String> appliedFilters;

  const JobRecommendationsResult({
    required this.jobs,
    required this.usingSampleData,
    required this.dataNotice,
    required this.appliedFilters,
  });

  factory JobRecommendationsResult.fromJson(Map<String, dynamic> json) {
    final rawJobs = json['jobs'];
    if (rawJobs is! List) {
      throw const FormatException('Missing jobs list.');
    }
    final rawFilters = json['applied_filters'];
    final filters = <String, String>{};
    if (rawFilters is Map) {
      for (final entry in rawFilters.entries) {
        filters[entry.key.toString()] = entry.value.toString();
      }
    }

    return JobRecommendationsResult(
      jobs: rawJobs
          .whereType<Map<String, dynamic>>()
          .map(JobListingItem.fromJson)
          .toList(),
      usingSampleData: (json['using_sample_data'] as bool?) ?? true,
      dataNotice: (json['data_notice'] as String?)?.trim() ?? '',
      appliedFilters: filters,
    );
  }
}
