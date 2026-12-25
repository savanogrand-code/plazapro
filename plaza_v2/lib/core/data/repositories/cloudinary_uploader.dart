import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../config/env.dart';
import '../../video/tour.dart' show lightTour;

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
      final res = await req.send().then(http.Response.fromStream).timeout(const Duration(seconds: 60));
      if (res.statusCode != 200) return null;
      return (jsonDecode(res.body) as Map<String, dynamic>)['secure_url'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Sends a video piece by piece, so a big one doesn't fill the phone's memory. Null when it didn't go through.
  static Future<String?> uploadVideo(XFile file, {required void Function(double) progress}) async {
    if (Env.cloudinaryCloudName.isEmpty) return null;
    try {
      final size = await file.length();
      var sent = 0;
      final pieces = file.openRead().map((p) {
        progress((sent += p.length) / size);
        return p;
      });
      final req = http.MultipartRequest('POST', Uri.parse('https://api.cloudinary.com/v1_1/${Env.cloudinaryCloudName}/video/upload'))
        ..fields['upload_preset'] = Env.cloudinaryVideoPreset
        ..fields['folder'] = 'housing_tours'
        ..files.add(http.MultipartFile('file', pieces, size, filename: file.name.isEmpty ? 'tour.mp4' : file.name));
      final res = await req.send().then(http.Response.fromStream).timeout(const Duration(minutes: 15));
      if (res.statusCode != 200) return null;
      final url = (jsonDecode(res.body) as Map<String, dynamic>)['secure_url'] as String?;
      // Making the small copy takes some seconds. Asking for it now means the first viewer doesn't wait.
      if (url != null && lightTour(url) != null) http.get(Uri.parse(lightTour(url)!), headers: {'range': 'bytes=0-1'}).ignore();
      return url;
    } catch (_) {
      return null;
    }
  }
}
