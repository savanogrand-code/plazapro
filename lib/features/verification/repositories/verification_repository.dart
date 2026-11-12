import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path/path.dart' as p;

final verificationRepositoryProvider = Provider<VerificationRepository>((ref) {
  try {
    return VerificationRepository(Supabase.instance.client);
  } catch (_) {
    return VerificationRepository();
  }
});

class VerificationRepository {
  final SupabaseClient? _client;
  static const _bucketName = 'verification-docs';

  VerificationRepository([this._client]);

  /// Extracts the relative storage object path from a full public or raw URL
  static String extractFilePath(String urlOrPath, {String bucketName = _bucketName}) {
    String cleanUrl = urlOrPath;
    if (cleanUrl.contains('?')) {
      cleanUrl = cleanUrl.split('?').first;
    }
    if (cleanUrl.contains('/$bucketName/')) {
      return cleanUrl.split('/$bucketName/').last;
    } else if (cleanUrl.startsWith('http')) {
      final uri = Uri.parse(cleanUrl);
      final segments = uri.pathSegments;
      final idx = segments.indexOf(bucketName);
      if (idx != -1 && idx + 1 < segments.length) {
        return segments.sublist(idx + 1).join('/');
      }
    }
    return cleanUrl;
  }

  Future<String> uploadDocument(
    String userId,
    String docType,
    XFile file,
  ) async {
    if (_client == null) throw StateError('Supabase is not initialized');
    final extension = p.extension(file.name);
    final fileName =
        '$userId/$docType-${DateTime.now().millisecondsSinceEpoch}$extension';

    final bytes = await file.readAsBytes();
    debugPrint('VERIFICATION UPLOAD: Uploading ${bytes.length} bytes to $fileName in bucket $_bucketName');

    try {
      await _client.storage
          .from(_bucketName)
          .uploadBinary(
            fileName,
            bytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
          );
      debugPrint('VERIFICATION UPLOAD: Success!');
    } catch (e) {
      debugPrint('VERIFICATION UPLOAD ERROR: $e');
      rethrow;
    }

    // Secure: generate a signed URL rather than exposing a permanent public URL
    try {
      return await _client.storage.from(_bucketName).createSignedUrl(fileName, 86400 * 30);
    } catch (_) {
      return fileName;
    }
  }

  /// Generates a temporary signed URL (default 60 minutes) for authorized viewing of a private KYC document.
  Future<String> getSignedDocumentUrl(String urlOrPath, {int expiresIn = 3600}) async {
    if (_client == null) return urlOrPath;
    try {
      final filePath = extractFilePath(urlOrPath, bucketName: _bucketName);
      return await _client.storage.from(_bucketName).createSignedUrl(filePath, expiresIn);
    } catch (e) {
      debugPrint('Error generating signed verification doc URL: $e');
      return urlOrPath;
    }
  }

  Future<void> submitVerification({
    required String userId,
    String? studentIdUrl,
    String? selfieWithIdUrl,
    String? matricNumber,
    String? ninUrl,
    String? propertyDocUrl,
  }) async {
    final kycData = <String, dynamic>{
      'user_id': userId,
      'status': 'pending',
      'submitted_at': DateTime.now().toUtc().toIso8601String(),
    };

    if (studentIdUrl != null) kycData['student_id_url'] = studentIdUrl;
    if (selfieWithIdUrl != null) kycData['selfie_with_id_url'] = selfieWithIdUrl;
    if (matricNumber != null) kycData['matric_number'] = matricNumber;
    if (ninUrl != null) kycData['nin_url'] = ninUrl;
    if (propertyDocUrl != null) kycData['property_doc_url'] = propertyDocUrl;

    try {
      if (_client != null) {
        // Upsert into isolated user_kyc table protected by strict RLS
        await _client.from('user_kyc').upsert(kycData);
        // Mark profile status as pending
        await _client.from('profiles').update({
          'verification_status': 'pending',
        }).eq('id', userId);
        debugPrint('VERIFICATION SUBMIT: Success!');
      }
    } catch (e) {
      debugPrint('VERIFICATION SUBMIT ERROR: $e');
      rethrow;
    }
  }
}
