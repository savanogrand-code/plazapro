class UserProfile {
  final String id;
  final String? email;
  final String? fullName;
  final String? username;
  final DateTime? usernameLastChangedAt;
  final int campusPoints;
  final String? role; // 'student', 'landlord', 'guest', 'both'
  final String? bio;
  final String? phoneNumber;
  final String? faculty;
  final String? department;
  final String? level;
  final String? matricNumber;
  final String? campusId;

  // Verification Fields
  final String verificationStatus; // 'unverified', 'pending', 'verified', 'rejected'
  final String? studentIdUrl;
  final String? selfieWithIdUrl;
  final String? ninUrl;
  final String? propertyDocUrl;
  final String? rejectionReason;
  final DateTime? verifiedAt;
  final String? avatarUrl;

  final bool isVerified;
  final bool isAdmin;
  final bool isSuspended;
  final DateTime createdAt;

  /// Convenience alias for [phoneNumber]
  String? get phone => phoneNumber;

  UserProfile({
    required this.id,
    this.email,
    this.fullName,
    this.username,
    this.usernameLastChangedAt,
    this.campusPoints = 0,
    this.role,
    this.bio,
    this.phoneNumber,
    this.faculty,
    this.department,
    this.level,
    this.matricNumber,
    this.campusId = 'fulafia',
    this.verificationStatus = 'unverified',
    this.studentIdUrl,
    this.selfieWithIdUrl,
    this.ninUrl,
    this.propertyDocUrl,
    this.rejectionReason,
    this.verifiedAt,
    this.avatarUrl,
    this.isVerified = false,
    this.isAdmin = false,
    this.isSuspended = false,
    required this.createdAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      email: json['email'] as String?,
      fullName: json['full_name'] as String?,
      username: json['username'] as String?,
      usernameLastChangedAt: json['username_last_changed_at'] != null
          ? DateTime.tryParse(json['username_last_changed_at'] as String)
          : null,
      campusPoints: json['campus_points'] as int? ?? 0,
      role: json['role'] as String?,
      bio: json['bio'] as String?,
      phoneNumber: json['phone_number'] as String?,
      faculty: json['faculty'] as String?,
      department: json['department'] as String?,
      level: json['level'] as String?,
      matricNumber: json['matric_number'] as String?,
      campusId: json['campus_id'] as String? ?? 'fulafia',
      verificationStatus:
          json['verification_status'] as String? ?? 'unverified',
      studentIdUrl: json['student_id_url'] as String?,
      selfieWithIdUrl: json['selfie_with_id_url'] as String?,
      ninUrl: json['nin_url'] as String?,
      propertyDocUrl: json['property_doc_url'] as String?,
      rejectionReason: json['rejection_reason'] as String?,
      verifiedAt: json['verified_at'] != null
          ? DateTime.tryParse(json['verified_at'] as String)
          : null,
      avatarUrl: json['avatar_url'] as String?,
      isVerified: json['is_verified'] as bool? ?? false,
      isAdmin: json['is_admin'] as bool? ?? false,
      isSuspended: json['is_suspended'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (email != null) 'email': email,
      if (fullName != null) 'full_name': fullName,
      if (username != null) 'username': username,
      if (usernameLastChangedAt != null)
        'username_last_changed_at': usernameLastChangedAt?.toIso8601String(),
      'campus_points': campusPoints,
      if (role != null) 'role': role,
      if (bio != null) 'bio': bio,
      if (phoneNumber != null) 'phone_number': phoneNumber,
      if (faculty != null) 'faculty': faculty,
      if (department != null) 'department': department,
      if (level != null) 'level': level,
      if (matricNumber != null) 'matric_number': matricNumber,
      if (campusId != null) 'campus_id': campusId,
      'verification_status': verificationStatus,
      if (studentIdUrl != null) 'student_id_url': studentIdUrl,
      if (selfieWithIdUrl != null) 'selfie_with_id_url': selfieWithIdUrl,
      if (ninUrl != null) 'nin_url': ninUrl,
      if (propertyDocUrl != null) 'property_doc_url': propertyDocUrl,
      if (rejectionReason != null) 'rejection_reason': rejectionReason,
      if (verifiedAt != null) 'verified_at': verifiedAt?.toIso8601String(),
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      'is_verified': isVerified,
      'is_admin': isAdmin,
      'is_suspended': isSuspended,
    };
  }

  UserProfile copyWith({
    String? id,
    String? email,
    String? fullName,
    String? username,
    DateTime? usernameLastChangedAt,
    int? campusPoints,
    String? role,
    String? bio,
    String? phoneNumber,
    String? faculty,
    String? department,
    String? level,
    String? matricNumber,
    String? campusId,
    String? verificationStatus,
    String? studentIdUrl,
    String? selfieWithIdUrl,
    String? ninUrl,
    String? propertyDocUrl,
    String? rejectionReason,
    DateTime? verifiedAt,
    String? avatarUrl,
    bool? isVerified,
    bool? isAdmin,
    bool? isSuspended,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      username: username ?? this.username,
      usernameLastChangedAt:
          usernameLastChangedAt ?? this.usernameLastChangedAt,
      campusPoints: campusPoints ?? this.campusPoints,
      role: role ?? this.role,
      bio: bio ?? this.bio,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      faculty: faculty ?? this.faculty,
      department: department ?? this.department,
      level: level ?? this.level,
      matricNumber: matricNumber ?? this.matricNumber,
      campusId: campusId ?? this.campusId,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      studentIdUrl: studentIdUrl ?? this.studentIdUrl,
      selfieWithIdUrl: selfieWithIdUrl ?? this.selfieWithIdUrl,
      ninUrl: ninUrl ?? this.ninUrl,
      propertyDocUrl: propertyDocUrl ?? this.propertyDocUrl,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isVerified: isVerified ?? this.isVerified,
      isAdmin: isAdmin ?? this.isAdmin,
      isSuspended: isSuspended ?? this.isSuspended,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
