import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/services/termii_service.dart';
import 'package:plaza/core/services/resend_service.dart';
import 'package:plaza/features/auth/models/user_profile.dart';
import 'package:plaza/features/auth/repositories/auth_repository.dart';

void main() {
  group('Auth Model & Service Tests', () {
    test('UserProfile JSON serialization and deserialization roundtrip', () {
      final now = DateTime.now();
      final profile = UserProfile(
        id: 'usr_test_123',
        fullName: 'Jane Doe',
        avatarUrl: 'https://example.com/avatar.jpg',
        role: 'student',
        verificationStatus: 'verified',
        isVerified: true,
        isSuspended: false,
        campusPoints: 120,
        createdAt: now,
      );

      final json = profile.toJson();
      expect(json['id'], 'usr_test_123');
      expect(json['full_name'], 'Jane Doe');
      expect(json['role'], 'student');
      expect(json['verification_status'], 'verified');
      expect(json['is_suspended'], false);
      expect(json['campus_points'], 120);

      final deserialized = UserProfile.fromJson(json);
      expect(deserialized.id, profile.id);
      expect(deserialized.fullName, profile.fullName);
      expect(deserialized.role, profile.role);
      expect(deserialized.verificationStatus, profile.verificationStatus);
      expect(deserialized.isSuspended, false);
      expect(deserialized.isVerified, true);
      expect(deserialized.campusPoints, 120);
    });

    test('TermiiVerifyResult holds secure server token hash and email', () {
      final result = TermiiVerifyResult(
        isVerified: true,
        phoneNumber: '+2348012345678',
        message: 'Successfully verified',
        tokenHash: 'secure_server_token_hash_xyz',
        email: '2348012345678@phone.plaza.app',
      );

      expect(result.isVerified, isTrue);
      expect(result.tokenHash, 'secure_server_token_hash_xyz');
      expect(result.email, '2348012345678@phone.plaza.app');
    });

    test('ResendEmailResult represents delivery status correctly', () {
      final success = ResendEmailResult(
        isSuccess: true,
        emailId: 'email_abc_123',
        message: 'Dispatched successfully',
        statusCode: 200,
      );

      expect(success.isSuccess, isTrue);
      expect(success.emailId, 'email_abc_123');

      final failure = ResendEmailResult(
        isSuccess: false,
        message: 'Rate limit exceeded',
        statusCode: 429,
      );

      expect(failure.isSuccess, isFalse);
      expect(failure.statusCode, 429);
    });

    test('AuthRepository graceful null-client degradation', () async {
      final repo = AuthRepository();
      expect(repo.currentUser, isNull);

      final stream = repo.authStateChanges;
      final events = await stream.toList();
      expect(events, isEmpty);

      final profile = await repo.getProfile('non_existent');
      expect(profile, isNull);
    });
  });
}
