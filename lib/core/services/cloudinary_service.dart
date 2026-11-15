import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import '../constants/app_constants.dart';

class CloudinaryService {
  static String get cloudName => AppConstants.cloudinaryCloudName;
  static String get apiKey => AppConstants.cloudinaryApiKey;
  static String get uploadPreset => AppConstants.cloudinaryUploadPreset;

  /// Uploads a video file to Cloudinary and returns the secure streaming/download URL
  static Future<String?> uploadVideo(XFile videoFile) async {
    try {
      final fileSize = await videoFile.length();
      const maxVideoBytes = 80 * 1024 * 1024; // 80 MB limit
      if (fileSize > maxVideoBytes) {
        throw Exception('Video tour exceeds the 80MB limit. Please record a shorter tour or compress the video.');
      }

      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/video/upload');
      final request = http.MultipartRequest('POST', uri);

      request.fields['upload_preset'] = uploadPreset;
      request.fields['folder'] = 'housing_tours';

      if (kIsWeb) {
        final bytes = await videoFile.readAsBytes();
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: videoFile.name,
          ),
        );
      } else {
        request.files.add(
          await http.MultipartFile.fromPath(
            'file',
            videoFile.path,
            filename: videoFile.name,
          ),
        );
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final secureUrl = data['secure_url'] as String?;
        return secureUrl;
      } else {
        debugPrint('Cloudinary upload error (${response.statusCode}): ${response.body}');
        if (response.body.contains('Upload preset not found')) {
          throw Exception(
            'Cloudinary preset "$uploadPreset" not found. Please enable an unsigned upload preset named "$uploadPreset" in your Cloudinary console.',
          );
        }
        throw Exception('Failed to upload video to Cloudinary: ${response.body}');
      }
    } catch (e) {
      debugPrint('Cloudinary Exception: $e');
      rethrow;
    }
  }

  /// Uploads an audio voice note to Cloudinary
  static Future<String?> uploadAudioFile(String filePath) async {
    try {
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/auto/upload');
      final request = http.MultipartRequest('POST', uri);

      request.fields['upload_preset'] = uploadPreset;
      request.fields['folder'] = 'chat_audio';

      final ext = kIsWeb ? 'webm' : (filePath.endsWith('.webm') ? 'webm' : 'm4a');
      final fileName = 'audio_${DateTime.now().millisecondsSinceEpoch}.$ext';

      if (kIsWeb) {
        final response = await http.get(Uri.parse(filePath));
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            response.bodyBytes,
            filename: fileName,
          ),
        );
      } else {
        request.files.add(
          await http.MultipartFile.fromPath(
            'file',
            filePath,
            filename: fileName,
          ),
        );
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['secure_url'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('Cloudinary Audio Upload Exception: $e');
      return null;
    }
  }

  static Future<Uint8List> _compressImageBytes(Uint8List originalBytes) async {
    try {
      final decoded = img.decodeImage(originalBytes);
      if (decoded == null) return originalBytes;
      if (decoded.width <= 1600 && originalBytes.lengthInBytes < 800 * 1024) {
        return originalBytes;
      }
      final resized = decoded.width > 1600
          ? img.copyResize(decoded, width: 1600)
          : decoded;
      return Uint8List.fromList(img.encodeJpg(resized, quality: 80));
    } catch (_) {
      return originalBytes;
    }
  }

  /// Uploads an image file to Cloudinary and returns the secure URL
  static Future<String?> uploadImage(XFile imageFile) async {
    try {
      final fileSize = await imageFile.length();
      if (fileSize > 15 * 1024 * 1024) {
        debugPrint('Cloudinary: Image exceeds 15MB limit.');
        return null;
      }

      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
      final request = http.MultipartRequest('POST', uri);

      request.fields['upload_preset'] = uploadPreset;
      request.fields['folder'] = 'chat_media';

      final rawBytes = await imageFile.readAsBytes();
      final bytes = await _compressImageBytes(rawBytes);

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: imageFile.name,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['secure_url'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('Cloudinary Image Upload Exception: $e');
      return null;
    }
  }

  /// Converts an mp4/mov video URL to a high-res .jpg poster thumbnail generated by Cloudinary
  static String? getVideoThumbnailUrl(String? videoUrl) {
    if (videoUrl == null || !videoUrl.contains('cloudinary.com')) return null;
    return videoUrl.replaceAll(RegExp(r'\.(mp4|mov|mkv|webm|avi)$', caseSensitive: false), '.jpg');
  }

  /// Upload a listing photo (housing or marketplace) to Cloudinary
  static Future<String?> uploadListingPhoto(XFile imageFile, {String folder = 'plaza/listings'}) async {
    try {
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
      final request = http.MultipartRequest('POST', uri);

      request.fields['upload_preset'] = 'plaza_listings';
      request.fields['folder'] = folder;

      final rawBytes = await imageFile.readAsBytes();
      final bytes = await _compressImageBytes(rawBytes);

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: imageFile.name,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['secure_url'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('Cloudinary Listing Photo Upload Exception: $e');
      return null;
    }
  }

  /// Upload a profile avatar to Cloudinary
  static Future<String?> uploadProfileAvatar(XFile imageFile) async {
    try {
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
      final request = http.MultipartRequest('POST', uri);

      request.fields['upload_preset'] = 'plaza_profiles';
      request.fields['folder'] = 'plaza/profiles';

      final rawBytes = await imageFile.readAsBytes();
      final bytes = await _compressImageBytes(rawBytes);

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: imageFile.name,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['secure_url'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('Cloudinary Avatar Upload Exception: $e');
      return null;
    }
  }

  /// Upload a marketplace photo to Cloudinary
  static Future<String?> uploadMarketplacePhoto(XFile imageFile) async {
    try {
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
      final request = http.MultipartRequest('POST', uri);

      request.fields['upload_preset'] = 'plaza_listings';
      request.fields['folder'] = 'plaza/marketplace';

      if (kIsWeb) {
        final bytes = await imageFile.readAsBytes();
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: imageFile.name,
          ),
        );
      } else {
        request.files.add(
          await http.MultipartFile.fromPath(
            'file',
            imageFile.path,
            filename: imageFile.name,
          ),
        );
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['secure_url'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('Cloudinary Marketplace Photo Upload Exception: $e');
      return null;
    }
  }
}
