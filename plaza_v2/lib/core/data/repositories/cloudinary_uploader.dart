import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../../config/env.dart';

/// Unsigned uploads through the same presets v1 uses, so new assets land in
/// the existing plaza/* folders. Returns the secure URL, or null on failure
/// so the caller can fall back to Supabase storage.
class CloudinaryUploader {
  static Future<String?> uploadImage(Uint8List bytes, {required String fileName, required String folder}) async {
    if (Env.cloudinaryCloudName.isEmpty) return null;
    try {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/${Env.cloudinaryCloudName}/image/upload'),
      )
        ..fields['upload_preset'] = Env.cloudinaryListingPreset
        ..fields['folder'] = folder
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));
      final res = await http.Response.fromStream(await req.send()).timeout(const Duration(seconds: 60));
      if (res.statusCode != 200) return null;
      return (jsonDecode(res.body) as Map<String, dynamic>)['secure_url'] as String?;
    } catch (_) {
      return null;
    }
  }
}
