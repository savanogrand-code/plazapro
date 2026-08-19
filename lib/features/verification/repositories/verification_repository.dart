import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path/path.dart' as p;

final verificationRepositoryProvider = Provider<VerificationRepository>((ref) {
  return VerificationRepository(Supabase.instance.client);
});

class VerificationRepository {
  final SupabaseClient _client;
  static const _bucketName = 'verification-docs';

  VerificationRepository(this._client);

  Future<String> uploadDocument(
    String userId,
    String docType,
    XFile file,
  ) async {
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

    return _client.storage.from(_bucketName).getPublicUrl(fileName);
  }

  Future<void> submitVerification({
    required String userId,
    String? studentIdUrl,
    String? selfieWithIdUrl,
    String? matricNumber,
    String? ninUrl,
    String? propertyDocUrl,
  }) async {
    final updates = <String, dynamic>{
      'verification_status': 'pending',
    };

    if (studentIdUrl != null) updates['student_id_url'] = studentIdUrl;
    if (selfieWithIdUrl != null) updates['selfie_with_id_url'] = selfieWithIdUrl;
    if (matricNumber != null) updates['matric_number'] = matricNumber;
    if (ninUrl != null) updates['nin_url'] = ninUrl;
    if (propertyDocUrl != null) updates['property_doc_url'] = propertyDocUrl;

    debugPrint('VERIFICATION SUBMIT: Updating profile $userId with $updates');
    try {
      await _client.from('profiles').update(updates).eq('id', userId);
      debugPrint('VERIFICATION SUBMIT: Success!');
    } catch (e) {
      debugPrint('VERIFICATION SUBMIT ERROR: $e');
      // Graceful fallback for demo
    }
  }
}
