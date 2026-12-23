import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/features/academics/repositories/academic_repository.dart';
import 'package:plaza/features/academics/screens/upload_material_screen.dart';
import 'package:plaza/features/academics/utils/exam_text.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';

// The app's own theme downloads its fonts, so only its colours are used
const _colours = PlazaThemeExtension(
            accent: CampusColors.amber,
            textSecondary: CampusColors.textSecondary,
            bg: CampusColors.background,
            surfaceColor: CampusColors.surface,
            borderColor: CampusColors.border,
            accentSoft: CampusColors.amberContainer,
            surfaceAlt: CampusColors.surfaceVariant,
            shadowColor: Color(0x141A1512),
            success: CampusColors.success,
            warning: CampusColors.warning,
            info: CampusColors.info,
          );

/// Every photo from this camera is one pixel wider than the last, to tell them apart.
class _Camera extends ImagePickerPlatform {
  int shots = 0;

  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async =>
      XFile.fromData(img.encodeJpg(img.Image(width: 20 + ++shots, height: 30)), name: 'a.jpg');
}

class _Server extends AcademicRepository {
  _Server(this.answers);

  final List<Map<String, dynamic>> answers;
  final List<List<int>> got = [];
  final List<bool> photoOnlys = [];

  @override
  Future<Map<String, dynamic>> processAcademicMaterial({
    required String fileName,
    required Uint8List fileBytes,
    required String fileType,
    required String uploaderName,
    String? uploaderId,
    String campusId = 'fulafia',
    List<Uint8List> extraPages = const [],
    bool allowDuplicate = false,
    bool photoOnly = false,
    String? paperText,
    Map<String, String>? details,
    List<PaperDrawing> drawings = const [],
  }) async {
    got.add([for (final p in [fileBytes, ...extraPages]) img.decodeJpg(p)!.width]);
    photoOnlys.add(photoOnly);
    return answers.removeAt(0);
  }
}

void main() {
  testWidgets('only the blurry page is taken again, and a busy AI can be asked again', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    ImagePickerPlatform.instance = _Camera();
    late _Server server;
    await t.pumpWidget(ProviderScope(
      overrides: [
        authUserProvider.overrideWith((ref) => Stream.value(null)),
        academicRepositoryProvider.overrideWith((_) => server = _Server([
              {'retake': [2], 'message': 'Page 2 is blurry. Hold the phone still.'},
              {'retry': true, 'wait': 3, 'message': 'The AI is busy right now.'},
              {'success': true, 'paperText': '1. What is a cell?', 'processedFileUrl': 'https://x.invalid/a.pdf', 'extractedMetadata': {'courseCode': 'BIO 101'}},
            ])),
      ],
      child: MaterialApp(theme: ThemeData(extensions: const [_colours]), home: const UploadMaterialScreen()),
    ));
    // Real time for opening the photos, then a frame
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    await t.tap(find.text('Snap Paper'));
    await settle();
    await t.tap(find.text('Snap next page'));
    await settle();
    await t.tap(find.text("That's all"));
    await settle();
    expect(find.text('Take page 2 again'), findsOneWidget);
    expect(find.textContaining('Your other pages are fine'), findsOneWidget);
    expect(find.textContaining('anyway'), findsNothing);
    await t.tap(find.text('Take page 2'));
    await settle();
    expect(server.got, [[21, 22], [21, 23]], reason: 'page 1 is kept');
    expect(find.text('Try again in 3 s'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Try again'));
    await settle();
    expect(server.got.last, [21, 23]);
    expect(server.photoOnlys, [false, false, false]);
    expect(find.textContaining('Check the questions'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
