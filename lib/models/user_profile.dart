/// Represents a Career Assistant user's profile stored in Cloud Firestore.
class UserProfile {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String country;
  final String degree;
  final String headline;
  final String targetRole;
  final bool emailVerified;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.country,
    required this.degree,
    this.headline = '',
    this.targetRole = '',
    this.emailVerified = false,
    this.createdAt,
    this.updatedAt,
  });

  /// Completion fraction from 0.0 to 1.0 across core profile fields.
  double get completionRatio {
    final fields = [name, email, phone, country, degree, targetRole];
    final filled = fields.where((value) => value.trim().isNotEmpty).length;
    return filled / fields.length;
  }

  /// Creates a copy with updated properties.
  UserProfile copyWith({
    String? uid,
    String? name,
    String? email,
    String? phone,
    String? country,
    String? degree,
    String? headline,
    String? targetRole,
    bool? emailVerified,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      country: country ?? this.country,
      degree: degree ?? this.degree,
      headline: headline ?? this.headline,
      targetRole: targetRole ?? this.targetRole,
      emailVerified: emailVerified ?? this.emailVerified,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Serializes this profile to a Firestore-compatible map.
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'phone': phone,
      'country': country,
      'degree': degree,
      'headline': headline,
      'targetRole': targetRole,
      'emailVerified': emailVerified,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  /// Deserializes a [UserProfile] from Firestore document data.
  factory UserProfile.fromMap(Map<String, dynamic> map, {String? fallbackUid}) {
    DateTime? parseDate(dynamic raw) {
      if (raw is DateTime) return raw;
      if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
      return null;
    }

    return UserProfile(
      uid: (map['uid'] as String?) ?? fallbackUid ?? '',
      name: (map['name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      country: (map['country'] as String?) ?? '',
      degree: (map['degree'] as String?) ?? '',
      headline: (map['headline'] as String?) ?? '',
      targetRole: (map['targetRole'] as String?) ?? '',
      emailVerified: (map['emailVerified'] as bool?) ?? false,
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
    );
  }
}
