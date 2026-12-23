enum StudyMaterialType {
  pastQuestion, // Past Exam Questions 📝
  handout, // Departmental Handouts & Slides 📖
  summary, // Exam Revision Summaries ⚡
  textbook, // Reference Textbooks 📚
}

extension StudyMaterialTypeX on StudyMaterialType {
  String get displayName {
    switch (this) {
      case StudyMaterialType.pastQuestion:
        return 'Past Questions';
      case StudyMaterialType.handout:
        return 'Lecture Handouts';
      case StudyMaterialType.summary:
        return 'Revision Summaries';
      case StudyMaterialType.textbook:
        return 'Course Textbooks';
    }
  }

  static StudyMaterialType fromString(String val) {
    switch (val.toLowerCase()) {
      case 'past_question':
      case 'pastquestion':
        return StudyMaterialType.pastQuestion;
      case 'handout':
        return StudyMaterialType.handout;
      case 'summary':
        return StudyMaterialType.summary;
      case 'textbook':
        return StudyMaterialType.textbook;
      default:
        return StudyMaterialType.pastQuestion;
    }
  }
}

class AcademicMaterial {
  final String id;
  final String courseCode; // e.g. "GST 111", "CSC 201"
  final String courseTitle; // e.g. "Data Structures & Algorithms"
  final String faculty; // e.g. "Science", "Arts", "Social Sciences"
  final String department; // e.g. "Computer Science", "Microbiology"
  final String level; // "100 Level", "200 Level", "300 Level", "400 Level", "500 Level"
  final String campusId; // e.g. "fulafia", "unilag"
  final StudyMaterialType materialType;
  final String fileUrl;
  final String fileFormat; // "PDF", "DOCX", "ZIP"
  final String fileSize; // e.g. "2.4 MB"
  final String sessionYear; // e.g. "2024/2025 Semester 1"
  final String uploaderName;
  final String uploaderRole; // "Course Rep", "Admin"
  final int downloadCount;
  final int upvoteCount;
  final String description;
  final DateTime createdAt;
  final bool hasWatermark;
  final bool isVerified;
  final String semester;
  final String? contentText;
  final String? uploaderId;

  /// What an admin needs to check a typed paper: {text, drawings, photos}.
  final Map<String, dynamic>? paper;

  AcademicMaterial({
    required this.id,
    required this.courseCode,
    required this.courseTitle,
    required this.faculty,
    required this.department,
    this.campusId = 'fulafia',
    required this.level,
    required this.materialType,
    required this.fileUrl,
    this.fileFormat = 'PDF',
    this.fileSize = '1.8 MB',
    this.sessionYear = '2024/2025',
    required this.uploaderName,
    this.uploaderRole = 'Course Rep',
    this.downloadCount = 0,
    this.upvoteCount = 0,
    required this.description,
    required this.createdAt,
    this.hasWatermark = true,
    this.isVerified = false,
    this.semester = 'First Semester',
    this.contentText,
    this.uploaderId,
    this.paper,
  });

  bool get isGeneralCourse =>
      courseCode.toUpperCase().startsWith('GST') ||
      courseCode.toUpperCase().startsWith('GNS') ||
      faculty.toLowerCase().contains('general');

  factory AcademicMaterial.fromJson(Map<String, dynamic> json) {
    return AcademicMaterial(
      id: json['id'] as String? ?? '',
      courseCode: json['course_code'] as String? ?? 'GST 111',
      courseTitle: json['course_title'] as String? ?? 'General Course',
      faculty: json['faculty'] as String? ?? 'Science',
      department: json['department'] as String? ?? 'Computer Science',
      campusId: json['campus_id'] as String? ?? 'fulafia',
      level: json['level'] as String? ?? '100 Level',
      materialType: StudyMaterialTypeX.fromString(json['material_type'] as String? ?? 'past_question'),
      fileUrl: json['file_url'] as String? ?? '',
      fileFormat: json['file_format'] as String? ?? 'PDF',
      fileSize: json['file_size'] as String? ?? '2.1 MB',
      sessionYear: json['session_year'] as String? ?? '2024/2025',
      uploaderName: json['uploader_name'] as String? ?? 'Departmental Rep',
      uploaderRole: json['uploader_role'] as String? ?? 'Course Rep',
      downloadCount: (json['download_count'] as num?)?.toInt() ?? 0,
      upvoteCount: (json['upvote_count'] as num?)?.toInt() ?? 0,
      description: json['description'] as String? ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      hasWatermark: json['has_watermark'] as bool? ?? true,
      isVerified: json['is_verified'] as bool? ?? false,
      semester: json['semester'] as String? ?? 'First Semester',
      contentText: json['content_text'] as String?,
      uploaderId: json['uploader_id'] as String?,
      paper: json['paper'] is Map ? Map<String, dynamic>.from(json['paper'] as Map) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'course_code': courseCode,
      'course_title': courseTitle,
      'faculty': faculty,
      'department': department,
      'campus_id': campusId,
      'level': level,
      'material_type': materialType.name,
      'file_url': fileUrl,
      'file_format': fileFormat,
      'file_size': fileSize,
      'session_year': sessionYear,
      'uploader_name': uploaderName,
      'uploader_role': uploaderRole,
      'download_count': downloadCount,
      'upvote_count': upvoteCount,
      'description': description,
      'created_at': createdAt.toIso8601String(),
      'has_watermark': hasWatermark,
      'is_verified': isVerified,
      'semester': semester,
      if (contentText != null) 'content_text': contentText,
      if (uploaderId != null) 'uploader_id': uploaderId,
      if (paper != null) 'paper': paper,
    };
  }

  AcademicMaterial copyWith({
    String? id,
    String? courseCode,
    String? courseTitle,
    String? faculty,
    String? department,
    String? campusId,
    String? level,
    StudyMaterialType? materialType,
    String? fileUrl,
    String? fileFormat,
    String? fileSize,
    String? sessionYear,
    String? uploaderName,
    String? uploaderRole,
    int? downloadCount,
    int? upvoteCount,
    String? description,
    DateTime? createdAt,
    bool? hasWatermark,
    bool? isVerified,
    String? semester,
    String? contentText,
    String? uploaderId,
  }) {
    return AcademicMaterial(
      id: id ?? this.id,
      courseCode: courseCode ?? this.courseCode,
      courseTitle: courseTitle ?? this.courseTitle,
      faculty: faculty ?? this.faculty,
      department: department ?? this.department,
      campusId: campusId ?? this.campusId,
      level: level ?? this.level,
      materialType: materialType ?? this.materialType,
      fileUrl: fileUrl ?? this.fileUrl,
      fileFormat: fileFormat ?? this.fileFormat,
      fileSize: fileSize ?? this.fileSize,
      sessionYear: sessionYear ?? this.sessionYear,
      uploaderName: uploaderName ?? this.uploaderName,
      uploaderRole: uploaderRole ?? this.uploaderRole,
      downloadCount: downloadCount ?? this.downloadCount,
      upvoteCount: upvoteCount ?? this.upvoteCount,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      hasWatermark: hasWatermark ?? this.hasWatermark,
      isVerified: isVerified ?? this.isVerified,
      semester: semester ?? this.semester,
      contentText: contentText ?? this.contentText,
      uploaderId: uploaderId ?? this.uploaderId,
      paper: paper,
    );
  }
}
