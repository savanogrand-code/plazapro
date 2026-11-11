import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/models/campus_model.dart';
import 'package:plaza/core/repositories/campus_repository.dart';
import 'package:plaza/core/services/document_cache_service.dart';
import 'package:plaza/core/utils/location_service.dart';
import 'package:plaza/features/academics/models/academic_material.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Multi-Campus Architecture & Academic Reader Tests', () {
    test('CampusModel serialization, deserialization and defaults', () {
      const campus = CampusModel(
        id: 'unilag',
        name: 'University of Lagos',
        shortName: 'UNILAG',
        city: 'Akoka',
        state: 'Lagos State',
        latitude: 6.5173,
        longitude: 3.3869,
        emailDomain: 'unilag.edu.ng',
        isActive: true,
        meetupSpots: ['Senate Building', 'Main Gate'],
      );

      final json = campus.toJson();
      expect(json['id'], 'unilag');
      expect(json['short_name'], 'UNILAG');
      expect(json['latitude'], 6.5173);
      expect(json['longitude'], 3.3869);
      expect(json['meetup_spots'], contains('Main Gate'));

      final deserialized = CampusModel.fromJson(json);
      expect(deserialized.id, 'unilag');
      expect(deserialized.name, 'University of Lagos');
      expect(deserialized.meetupSpots.length, 2);

      // Verify built-in seeded campuses
      expect(CampusModel.defaultCampuses.length, greaterThanOrEqualTo(8));
      expect(CampusModel.fulafia.id, 'fulafia');
      expect(CampusModel.fulafia.latitude, 8.5060);
      expect(CampusModel.fulafia.longitude, 8.5227);
    });

    test('CampusRepository graceful null-client fallback', () async {
      final repo = CampusRepository(null);

      // Returns default seeded campuses when offline / uninitialized
      final campuses = await repo.getActiveCampuses();
      expect(campuses, isNotEmpty);
      expect(campuses.any((c) => c.id == 'fulafia'), isTrue);
      expect(campuses.any((c) => c.id == 'unilag'), isTrue);

      // Lookup known campus
      final fulafia = await repo.getCampusById('fulafia');
      expect(fulafia.shortName, 'FULAFIA');

      // Lookup unknown campus defaults to FULAFIA launch campus
      final fallback = await repo.getCampusById('unknown_school');
      expect(fallback.id, 'fulafia');

      // Submit campus request simulation fallback
      final requestSuccess = await repo.submitCampusRequest(
        campusName: 'Lagos State University (LASU)',
        state: 'Lagos',
        studentEmail: 'student@lasu.edu.ng',
      );
      expect(requestSuccess, isTrue);
    });

    test('LocationUtils dynamic campus distance calculations', () {
      // Point 500m north of FULAFIA gate
      final distKm = LocationUtils.distanceToCampusInKm(
        lat: 8.5105,
        lng: 8.5227,
        campus: CampusModel.fulafia,
      );
      expect(distKm, isNotNull);
      expect(distKm!, closeTo(0.5, 0.05));

      // Test badge formatting
      expect(LocationUtils.formatDistance(0.4), '400 m to gate');
      expect(LocationUtils.formatDistance(1.8), '1.8 km to gate');
      expect(LocationUtils.formatDistance(null), 'Distance unavailable');

      // Walking time estimates
      expect(LocationUtils.estimateWalkingMinutes(1.0), 13);
      expect(LocationUtils.estimateWalkingMinutes(0.5), 6);
    });

    test('AcademicMaterial GST/GNS general course identification & campus scoping', () {
      final gstMaterial = AcademicMaterial(
        id: 'mat_gst_01',
        courseCode: 'GST 111',
        courseTitle: 'Use of English & Communication',
        faculty: 'General Studies',
        department: 'General Studies',
        campusId: 'fulafia',
        level: '100 Level',
        materialType: StudyMaterialType.pastQuestion,
        fileUrl: 'https://storage.supabase.co/academic-docs/gst111.pdf',
        uploaderName: 'Ibrahim Sani',
        description: 'First semester past questions with verified answer keys',
        createdAt: DateTime.now(),
      );

      final cscMaterial = AcademicMaterial(
        id: 'mat_csc_01',
        courseCode: 'CSC 201',
        courseTitle: 'Computer Programming I',
        faculty: 'Science',
        department: 'Computer Science',
        campusId: 'fulafia',
        level: '200 Level',
        materialType: StudyMaterialType.handout,
        fileUrl: 'https://storage.supabase.co/academic-docs/csc201.pdf',
        uploaderName: 'Course Rep',
        description: 'Lecture notes on OOP',
        createdAt: DateTime.now(),
      );

      expect(gstMaterial.isGeneralCourse, isTrue);
      expect(cscMaterial.isGeneralCourse, isFalse);

      final json = gstMaterial.toJson();
      expect(json['campus_id'], 'fulafia');
      expect(json['course_code'], 'GST 111');

      final deserialized = AcademicMaterial.fromJson(json);
      expect(deserialized.campusId, 'fulafia');
      expect(deserialized.isGeneralCourse, isTrue);
    });

    test('DocumentCacheService handles missing files gracefully', () async {
      // An uncached document returns null path
      final cached = await DocumentCacheService.getCachedFilePath('non_existent_mat_999');
      expect(cached, isNull);

      final isCached = await DocumentCacheService.isDocumentCached('non_existent_mat_999');
      expect(isCached, isFalse);

      final removed = await DocumentCacheService.removeCachedDocument('non_existent_mat_999');
      expect(removed, isFalse);
    });
  });
}
