import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'encode_io.dart' if (dart.library.js_interop) 'encode_web.dart' as encoder;

/// Phone cameras make files of 3–12 MB; anything far bigger isn't a normal photo.
const maxPhotoBytes = 40 * 1024 * 1024;

/// A picked picture made ready to send: upright, at most [maxSide] across, JPEG, and without
/// the hidden details cameras add, such as where it was taken. Throws [PhotoProblem] when it can't be used.
Future<Uint8List> preparePhoto(XFile file, {int maxSide = 1800}) async {
  final Uint8List raw;
  try {
    if (await file.length() > maxPhotoBytes) throw const PhotoProblem('That photo is too big. Choose one under 40 MB.');
    raw = await file.readAsBytes();
  } on PhotoProblem {
    rethrow;
  } catch (_) {
    throw const PhotoProblem("We couldn't open that photo. Choose it again.");
  }
  final jpg = raw.isEmpty ? null : await encoder.toJpeg(raw, maxSide);
  if (jpg == null || jpg.isEmpty) throw const PhotoProblem("That file can't be used. Choose a JPG or PNG photo.");
  return jpg;
}

/// A video filmed just before Android closed Plaza. The form takes it from here.
final lostVideo = ValueNotifier<XFile?>(null);

class PhotoProblem implements Exception {
  const PhotoProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

enum PhotoState { preparing, ready, uploading, saved, failed }

class PhotoItem {
  PhotoItem.saved(String this.url) : state = PhotoState.saved;
  PhotoItem.picked() : state = PhotoState.preparing;
  String? url;
  Uint8List? bytes;
  PhotoState state;
}

/// The photos on a form. The first one is the cover. Nothing is uploaded until [upload], and photos
/// that went through are kept, so trying again only sends the rest.
class PhotoSet extends ChangeNotifier {
  PhotoSet({this.max = 8, List<String> saved = const []}) : items = [for (final u in saved) PhotoItem.saved(u)];
  final int max;
  final List<PhotoItem> items;
  bool _gone = false;

  bool get isEmpty => items.isEmpty;
  bool get isFull => items.length >= max;
  bool get preparing => items.any((p) => p.state == PhotoState.preparing);
  int get saved => items.where((p) => p.state == PhotoState.saved).length;
  List<String> get urls => [for (final p in items) ?p.url];

  void _tell() {
    if (!_gone) notifyListeners();
  }

  /// Adds what fits and returns something to tell the person, if anything went wrong.
  Future<String?> add(List<XFile> files) async {
    final fits = files.take(max - items.length).toList();
    String? note = fits.length < files.length ? 'You can add up to $max photos, so we kept the first ones.' : null;
    final slots = [for (final _ in fits) PhotoItem.picked()];
    items.addAll(slots);
    _tell();
    for (final (i, f) in fits.indexed) {
      // One at a time: several full-size photos at once can crash a small phone.
      if (!items.contains(slots[i])) continue;
      try {
        slots[i].bytes = await preparePhoto(f);
        slots[i].state = PhotoState.ready;
      } on PhotoProblem catch (e) {
        items.remove(slots[i]);
        note = e.message;
      }
      _tell();
    }
    return note;
  }

  void remove(PhotoItem p) {
    items.remove(p);
    _tell();
  }

  void makeCover(PhotoItem p) {
    if (items.remove(p)) items.insert(0, p);
    _tell();
  }

  /// Sends the photos that aren't up yet, three at a time, and returns every link in order.
  Future<List<String>> upload(Future<String> Function(Uint8List bytes) send) async {
    final waiting = items.where((p) => p.url == null && p.bytes != null).toList();
    Future<void> worker() async {
      while (waiting.isNotEmpty) {
        final p = waiting.removeAt(0)..state = PhotoState.uploading;
        _tell();
        try {
          p.url = await send(p.bytes!);
          p.state = PhotoState.saved;
        } catch (e) {
          debugPrint('photo upload failed: $e');
          p.state = PhotoState.failed;
        }
        _tell();
      }
    }

    await Future.wait([worker(), worker(), worker()]);
    final failed = items.where((p) => p.state == PhotoState.failed).length;
    if (failed > 0) {
      throw PhotoProblem("$failed photo${failed == 1 ? '' : 's'} didn't upload. Check your connection and tap the button again. The rest are kept.");
    }
    return urls;
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}
