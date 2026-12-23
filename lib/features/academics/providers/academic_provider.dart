import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import '../models/academic_material.dart';
import '../repositories/academic_repository.dart';

class AcademicFilterState {
  final String faculty; // 'All', 'Science', 'Arts & Humanities', etc.
  final String level; // 'All', '100 Level', '200 Level', etc.
  final StudyMaterialType? materialType; // null = all
  final String searchQuery;

  const AcademicFilterState({
    this.faculty = 'All',
    this.level = 'All',
    this.materialType,
    this.searchQuery = '',
  });

  AcademicFilterState copyWith({
    String? faculty,
    String? level,
    StudyMaterialType? materialType,
    bool clearMaterialType = false,
    String? searchQuery,
  }) {
    return AcademicFilterState(
      faculty: faculty ?? this.faculty,
      level: level ?? this.level,
      materialType: clearMaterialType ? null : (materialType ?? this.materialType),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

final academicFilterProvider = StateProvider<AcademicFilterState>((ref) {
  return const AcademicFilterState();
});

final academicMaterialsFeedProvider = FutureProvider<List<AcademicMaterial>>((ref) async {
  final repo = ref.watch(academicRepositoryProvider);
  final filter = ref.watch(academicFilterProvider);
  final activeCampus = ref.watch(activeCampusProvider);

  return repo.getMaterials(
    campusId: activeCampus.id,
    faculty: filter.faculty,
    level: filter.level,
    materialType: filter.materialType,
    searchQuery: filter.searchQuery,
  );
});

class UpvoteMaterialController extends StateNotifier<AsyncValue<void>> {
  final AcademicRepository _repo;
  final Ref _ref;

  UpvoteMaterialController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<void> upvote(String materialId) async {
    await _repo.upvoteMaterial(materialId);
    _ref.invalidate(academicMaterialsFeedProvider);
  }
}

final upvoteMaterialControllerProvider =
    StateNotifierProvider<UpvoteMaterialController, AsyncValue<void>>((ref) {
  return UpvoteMaterialController(ref.watch(academicRepositoryProvider), ref);
});

class UploadMaterialController extends StateNotifier<AsyncValue<void>> {
  final AcademicRepository _repo;
  final Ref _ref;

  UploadMaterialController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<AcademicMaterial?> upload({
    required String courseCode,
    required String courseTitle,
    required String faculty,
    required String department,
    required String level,
    required StudyMaterialType materialType,
    required String fileUrl,
    required String description,
    String fileFormat = 'PDF',
    String fileSize = '2.4 MB',
    String sessionYear = '2024/2025',
    String? uploaderId,
    String? contentText,
    String? semester,
    bool hasWatermark = true,
    bool isVerified = false,
    String? fileHash,
    Map<String, dynamic>? paper,
  }) async {
    state = const AsyncValue.loading();
    try {
      final profile = _ref.read(userProfileProvider).value;
      final activeCampus = _ref.read(activeCampusProvider);

      final isAdminOrCourseRep = profile?.isAdmin == true || profile?.role == 'Course Rep';
      final shouldVerify = isVerified || isAdminOrCourseRep;

      final data = <String, dynamic>{
        'course_code': courseCode.toUpperCase(),
        'course_title': courseTitle,
        'faculty': faculty,
        'department': department,
        'campus_id': activeCampus.id,
        'level': level,
        'material_type': materialType.name,
        'file_url': fileUrl,
        'file_format': fileFormat,
        'file_size': fileSize,
        'session_year': sessionYear,
        'uploader_name': profile?.fullName ?? 'Course Rep',
        'uploader_role': profile?.isAdmin == true ? 'Admin' : (profile?.role == 'Course Rep' ? 'Course Rep' : 'Student Contributor'),
        'is_verified': shouldVerify,
        if (uploaderId != null) 'uploader_id': uploaderId,
        if (contentText != null) 'content_text': contentText,
        if (semester != null) 'semester': semester,
        'has_watermark': hasWatermark,
        if (fileHash != null) 'file_hash': fileHash,
        if (paper != null) 'paper': paper,
        'download_count': 0,
        'upvote_count': 0,
        'description': description,
      };

      final created = await _repo.uploadMaterial(data);
      _ref.invalidate(academicMaterialsFeedProvider);
      state = const AsyncValue.data(null);
      return created;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final uploadMaterialControllerProvider =
    StateNotifierProvider<UploadMaterialController, AsyncValue<void>>((ref) {
  return UploadMaterialController(ref.watch(academicRepositoryProvider), ref);
});

class SavedAcademicMaterialsNotifier extends StateNotifier<Set<String>> {
  SavedAcademicMaterialsNotifier() : super({'acad-1', 'acad-2'});

  void toggleBookmark(String materialId) {
    if (state.contains(materialId)) {
      state = {...state}..remove(materialId);
    } else {
      state = {...state, materialId};
    }
  }

  bool isBookmarked(String materialId) => state.contains(materialId);
}

final savedAcademicMaterialsProvider =
    StateNotifierProvider<SavedAcademicMaterialsNotifier, Set<String>>((ref) {
  return SavedAcademicMaterialsNotifier();
});

