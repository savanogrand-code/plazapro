import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/verification/repositories/verification_repository.dart';
import 'package:plaza/features/academics/repositories/academic_repository.dart';

void main() {
  group('Storage Isolation & Signed URL Tests', () {
    test('VerificationRepository extracts relative file path from public Supabase URL', () {
      const publicUrl =
          'https://plazapro-5d0fc.supabase.co/storage/v1/object/public/verification-docs/user_987/student_id-12345.png';
      final path = VerificationRepository.extractFilePath(publicUrl);
      expect(path, 'user_987/student_id-12345.png');
    });

    test('VerificationRepository extracts path from signed Supabase URL with query params', () {
      const signedUrl =
          'https://plazapro-5d0fc.supabase.co/storage/v1/object/sign/verification-docs/user_987/selfie-54321.jpg?token=abc123token';
      final path = VerificationRepository.extractFilePath(signedUrl);
      expect(path, 'user_987/selfie-54321.jpg');
    });

    test('VerificationRepository preserves raw relative storage path', () {
      const rawPath = 'user_987/nin_doc.pdf';
      final path = VerificationRepository.extractFilePath(rawPath);
      expect(path, 'user_987/nin_doc.pdf');
    });

    test('VerificationRepository extracts path with custom bucket parameter', () {
      const academicUrl =
          'https://plazapro-5d0fc.supabase.co/storage/v1/object/public/academic-docs/csc301/lecture_notes.pdf';
      final path = VerificationRepository.extractFilePath(
        academicUrl,
        bucketName: 'academic-docs',
      );
      expect(path, 'csc301/lecture_notes.pdf');
    });

    test('AcademicRepository uses dedicated decoupled academic-docs bucket', () {
      expect(AcademicRepository.bucketName, 'academic-docs');
    });

    test('VerificationRepository gracefully falls back when client is uninitialized', () async {
      final repo = VerificationRepository();
      const testPath = 'user_987/test.png';
      // In uninitialized test context, returns original URL/path without throwing
      final result = await repo.getSignedDocumentUrl(testPath);
      expect(result, testPath);
    });
  });
}
