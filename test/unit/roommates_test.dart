import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/roommates/models/roommate_model.dart';
import 'package:plaza/features/roommates/utils/compatibility_calc.dart';

void main() {
  group('Roommates Model & Compatibility Calculator Tests', () {
    test('RoommateHabits JSON serialization and label getters', () {
      const habits = RoommateHabits(
        sleep: 'night_owl',
        cleanliness: 'neat',
        studyNoise: 'silent',
        visitors: 'no_overnight',
        cooking: 'cook_together',
        lifestyle: 'non_smoker',
        genderPref: 'male_only',
      );

      final json = habits.toJson();
      expect(json['sleep'], 'night_owl');
      expect(json['cleanliness'], 'neat');
      expect(json['study_noise'], 'silent');
      expect(json['visitors'], 'no_overnight');
      expect(json['cooking'], 'cook_together');
      expect(json['lifestyle'], 'non_smoker');
      expect(json['gender_pref'], 'male_only');

      final deserialized = RoommateHabits.fromJson(json);
      expect(deserialized.sleep, habits.sleep);
      expect(deserialized.cleanliness, habits.cleanliness);
      expect(deserialized.studyNoise, habits.studyNoise);
      expect(deserialized.visitors, habits.visitors);
      expect(deserialized.cooking, habits.cooking);

      expect(habits.sleepLabel, contains('Night Owl'));
      expect(habits.cleanlinessLabel, contains('Ultra Neat'));
      expect(habits.studyLabel, contains('Silence'));
      expect(habits.visitorsLabel, contains('No Overnight'));
      expect(habits.cookingLabel, contains('Cook Together'));
    });

    test('RoommateRequest multi-campus JSON roundtrip and copyWith', () {
      final now = DateTime.now();
      final req = RoommateRequest(
        id: 'req_roomie_001',
        userId: 'usr_student_01',
        campusId: 'fulafia',
        userName: 'Amina Bello',
        gender: 'Female',
        faculty: 'Science',
        department: 'Microbiology',
        level: '300 Level',
        hasRoom: true,
        roomType: 'Self-Contain',
        preferredLocation: 'Precious Lodge, Lafia Gate',
        budgetMax: 90000,
        rentSplit: 45000,
        moveInTimeline: 'Immediate',
        habits: const RoommateHabits(
          sleep: 'early_bird',
          cleanliness: 'neat',
        ),
        bioNote: 'Studious, tidy and respectful roommate wanted for self-contain flat.',
        photos: ['https://res.cloudinary.com/plazapro/image/upload/v1/roommates/room1.jpg'],
        isVerified: true,
        status: 'active',
        createdAt: now,
      );

      final json = req.toJson();
      expect(json['id'], 'req_roomie_001');
      expect(json['campus_id'], 'fulafia');
      expect(json['user_name'], 'Amina Bello');
      expect(json['room_type'], 'Self-Contain');
      expect(json['move_in_timeline'], 'Immediate');
      expect(json['is_verified'], isTrue);
      expect(json['budget_max'], 90000);
      expect(json['rent_split'], 45000);

      final deserialized = RoommateRequest.fromJson(json);
      expect(deserialized.id, req.id);
      expect(deserialized.campusId, 'fulafia');
      expect(deserialized.roomType, 'Self-Contain');
      expect(deserialized.moveInTimeline, 'Immediate');
      expect(deserialized.isVerified, isTrue);
      expect(deserialized.photos.length, 1);

      // Test copyWith
      final updated = req.copyWith(
        status: 'matched',
        budgetMax: 100000,
      );
      expect(updated.status, 'matched');
      expect(updated.budgetMax, 100000);
      expect(updated.id, req.id);
      expect(updated.campusId, 'fulafia');
    });

    test('CompatibilityCalculator computes high match score for aligned habits', () {
      const student1 = RoommateHabits(
        sleep: 'night_owl',
        cleanliness: 'neat',
        studyNoise: 'silent',
        visitors: 'weekends_only',
        cooking: 'cook_together',
      );

      const student2 = RoommateHabits(
        sleep: 'night_owl',
        cleanliness: 'neat',
        studyNoise: 'silent',
        visitors: 'weekends_only',
        cooking: 'cook_together',
      );

      final result = CompatibilityCalculator.calculate(student1, student2);

      expect(result.scorePercentage, greaterThanOrEqualTo(85));
      expect(result.verdict, contains('Exceptional Roomie Match'));
      expect(result.matchingHighlights, isNotEmpty);
      expect(result.frictionPoints, isEmpty);
      expect(result.matchingHighlights, anyElement(contains('Night Owls')));
      expect(result.matchingHighlights, anyElement(contains('Ultra-Neat')));
    });

    test('CompatibilityCalculator detects habit frictions and deducts score', () {
      const studentA = RoommateHabits(
        sleep: 'early_bird',
        cleanliness: 'neat',
        studyNoise: 'silent',
        visitors: 'no_overnight',
      );

      const studentB = RoommateHabits(
        sleep: 'night_owl',
        cleanliness: 'relaxed',
        studyNoise: 'music_ok',
        visitors: 'welcome',
      );

      final result = CompatibilityCalculator.calculate(studentA, studentB);

      expect(result.scorePercentage, lessThan(50));
      expect(result.verdict, contains('Potential Habit Conflicts'));
      expect(result.frictionPoints, isNotEmpty);
      expect(result.frictionPoints, anyElement(contains('sleep cycles')));
      expect(result.frictionPoints, anyElement(contains('tidiness')));
      expect(result.frictionPoints, anyElement(contains('Visitor rules')));
    });

    test('CompatibilityCalculator awards bonuses for shared department and aligned budget', () {
      const habits1 = RoommateHabits(
        sleep: 'night_owl',
        cleanliness: 'neat',
        studyNoise: 'silent',
        visitors: 'weekends_only',
        cooking: 'cook_together',
      );
      const habits2 = RoommateHabits(
        sleep: 'night_owl',
        cleanliness: 'neat',
        studyNoise: 'silent',
        visitors: 'weekends_only',
        cooking: 'cook_together',
      );

      final result = CompatibilityCalculator.calculate(
        habits1,
        habits2,
        userDepartment: 'Computer Science',
        candidateDepartment: 'Computer Science',
        userFaculty: 'Science',
        candidateFaculty: 'Science',
        userBudget: 150000,
        candidateBudget: 160000,
      );

      expect(result.scorePercentage, greaterThanOrEqualTo(90));
      expect(result.matchingHighlights, anyElement(contains('Same Academic Department')));
      expect(result.matchingHighlights, anyElement(contains('Aligned Budget Target')));
    });

    test('CompatibilityCalculator flags extreme budget disparity', () {
      const habits1 = RoommateHabits();
      const habits2 = RoommateHabits();

      final result = CompatibilityCalculator.calculate(
        habits1,
        habits2,
        userBudget: 100000,
        candidateBudget: 300000,
      );

      expect(result.frictionPoints, anyElement(contains('Budget disparity')));
    });

    test('Multi-campus roommate request filtering', () {
      final now = DateTime.now();
      final requests = [
        RoommateRequest(
          id: 'r1',
          userId: 'u1',
          campusId: 'fulafia',
          userName: 'Chidi',
          hasRoom: true,
          preferredLocation: 'Gate 1',
          budgetMax: 60000,
          rentSplit: 30000,
          habits: const RoommateHabits(),
          bioNote: '',
          createdAt: now,
        ),
        RoommateRequest(
          id: 'r2',
          userId: 'u2',
          campusId: 'unilag',
          userName: 'Femi',
          hasRoom: false,
          preferredLocation: 'Yaba',
          budgetMax: 200000,
          rentSplit: 100000,
          habits: const RoommateHabits(),
          bioNote: '',
          createdAt: now,
        ),
        RoommateRequest(
          id: 'r3',
          userId: 'u3',
          campusId: 'fulafia',
          userName: 'Zainab',
          hasRoom: false,
          preferredLocation: 'Mararaba',
          budgetMax: 70000,
          rentSplit: 35000,
          habits: const RoommateHabits(),
          bioNote: '',
          createdAt: now,
        ),
      ];

      final fulafiaPosts = requests.where((r) => r.campusId == 'fulafia').toList();
      expect(fulafiaPosts.length, 2);
      expect(fulafiaPosts.map((r) => r.id), containsAll(['r1', 'r3']));

      final unilagPosts = requests.where((r) => r.campusId == 'unilag').toList();
      expect(unilagPosts.length, 1);
      expect(unilagPosts.first.id, 'r2');
    });
  });
}
