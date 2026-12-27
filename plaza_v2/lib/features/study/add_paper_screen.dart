import 'dart:async';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;
import '../../core/campus.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../create/post_form.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import 'check_paper_screen.dart';
import 'clean_photo.dart';
import 'exam_text.dart';
import 'study_data.dart';
import '../../core/motion/celebrate.dart';

const _maxBytes = 25 * 1024 * 1024, _maxPages = 12;

/// Snap a paper, check the words the AI typed out, and send it to an admin.
class AddPaperScreen extends ConsumerStatefulWidget {
  const AddPaperScreen({super.key});
  @override
  ConsumerState<AddPaperScreen> createState() => _AddPaperState();
}

class _AddPaperState extends ConsumerState<AddPaperScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController(), _title = TextEditingController(), _faculty = TextEditingController();
  final _department = TextEditingController(), _session = TextEditingController(), _about = TextEditingController();
  String _level = '100 Level', _semester = semesters.first, _type = 'pastQuestion';

  String _fileName = '';
  Uint8List? _pdf; // the picked PDF
  List<Uint8List> _photos = const []; // or the photos of a paper, in page order

  bool _reading = false, _sending = false, _tried = false;
  String? _said;

  // What the server made of it
  String? _url, _hash, _size, _words;
  String _paperText = ''; // the typed questions; empty when the photos themselves were stamped
  List<PaperDrawing> _drawings = const [];
  Map<String, dynamic>? _paper;
  bool _readTwice = true, _checked = false;

  /// What the clean paper was last made from. It is made again when any of it changed.
  String _madeFrom = '';

  bool get _has => _pdf != null || _photos.isNotEmpty;
  bool get _busy => _reading || _sending;

  Map<String, String> get _details => {
        'courseCode': _code.text.trim().toUpperCase(),
        'courseTitle': _title.text.trim(),
        'faculty': _faculty.text.trim(),
        'department': _department.text.trim(),
        'level': _level,
        'sessionYear': _session.text.trim(),
        'semester': _semester,
        'materialType': _type,
      };
  String get _now => '$_paperText|$_details|${[for (final d in _drawings) d.toJson()]}';

  @override
  void dispose() {
    for (final c in [_code, _title, _faculty, _department, _session, _about]) {
      c.dispose();
    }
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  /// Takes the picked paper away again.
  void _drop() => setState(() {
        _reading = false;
        _pdf = null;
        _photos = const [];
        _said = _url = _hash = _size = _words = null;
        _paperText = '';
        _drawings = const [];
        _paper = null;
        _checked = false;
      });

  Future<void> _pickPdf() async {
    try {
      final f = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf'], uniformTypeIdentifiers: ['com.adobe.pdf'])]);
      if (f == null || !mounted) return;
      if (await f.length() > _maxBytes) return _say('That file is over 25 MB. Choose a smaller one.');
      final bytes = await f.readAsBytes();
      if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') return _say("That isn't a PDF. Choose a PDF, or add photos.");
      if (mounted) await _process(name: f.name, pdf: bytes);
    } catch (_) {
      if (mounted) _say("Couldn't open that file. Try another one.");
    }
  }

  Future<void> _pickPhotos() async {
    try {
      final files = await ImagePicker().pickMultiImage(limit: _maxPages);
      if (files.isEmpty || !mounted) return;
      final pages = [for (final f in files.take(_maxPages)) await f.readAsBytes()];
      if (mounted) await _process(name: files.first.name, photos: pages);
    } catch (_) {
      if (mounted) _say("Couldn't open those photos. Try again.");
    }
  }

  Future<void> _snap() async {
    try {
      final pages = <Uint8List>[];
      while (pages.length < _maxPages) {
        final shot = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 92);
        if (shot != null) pages.add(await cleanPhoto(await shot.readAsBytes())); // smaller at once: full photos of many pages fill the phone's memory
        if (pages.isEmpty || !mounted) return;
        final more = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (c) => AlertDialog(
            title: Text(pages.length == 1 ? 'Page 1 added' : '${pages.length} pages added'),
            content: const Text('Does the paper have another page?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Snap next page')),
              FilledButton(onPressed: () => Navigator.pop(c, false), child: const Text("That's all")),
            ],
          ),
        );
        if (!mounted) return;
        if (more != true) break;
      }
      await _process(name: 'Exam.jpg', photos: pages, cleaned: true);
    } catch (_) {
      if (mounted) _say("The camera didn't open. Allow it in your phone settings, or choose photos.");
    }
  }

  Future<Map<String, dynamic>> _call({bool photoOnly = false, bool remake = false}) async {
    final me = await ref.read(myProfileProvider.future);
    return ref.read(studyProvider).process(
          fileName: _fileName,
          pages: _pdf != null ? [_pdf!] : _photos,
          pdf: _pdf != null,
          name: me?.displayName ?? 'Plaza member',
          campus: ref.read(campusProvider).id,
          photoOnly: photoOnly,
          paperText: remake ? _paperText : null,
          details: _details,
          drawings: _drawings,
        );
  }

  Future<void> _process({required String name, Uint8List? pdf, List<Uint8List> photos = const [], bool cleaned = false, bool photoOnly = false}) async {
    _drop();
    setState(() {
      _fileName = name;
      _pdf = pdf;
      _photos = photos;
      _reading = true;
    });
    try {
      if (photos.isNotEmpty && !cleaned) {
        photos = [for (final p in photos) await cleanPhoto(p)];
        if (!mounted) return;
        setState(() => _photos = photos);
      }
      if (photos.fold(0, (n, p) => n + p.length) > _maxBytes) {
        _drop();
        return _say('Those photos are too big together. Send fewer pages.');
      }
      final r = await _call(photoOnly: photoOnly);
      if (!mounted) return;
      if (r['retry'] == true) return await _askAgain('${r['message']}', wait: (r['wait'] as num? ?? 0).toInt());
      if (r['retake'] is List) return await _retake([for (final p in r['retake'] as List) (p as num).toInt()], '${r['message']}', photoOnly: photoOnly); // unclear pages are never used
      if (r['isWatermarkedByPlaza'] == true || r['isDuplicate'] == true) return await _known(r);
      if (r['success'] != true) throw StateError('no result');
      _fill(r);
    } catch (e) {
      if (!mounted) return;
      final said = e is FunctionException && e.status < 500 && e.details is Map ? (e.details as Map)['error'] : null;
      if (said != null) {
        _drop();
        return _say('$said');
      }
      if (_photos.isNotEmpty) return _askAgain("The paper couldn't be read. Check your connection, then try again. Your photos are still here."); // a photo only goes on after the server checked it
      setState(() {
        _reading = false;
        _said = "We couldn't read this PDF for you. Fill in the details and send it as it is.";
      });
    }
  }

  void _fill(Map<String, dynamic> r) {
    final meta = r['extractedMetadata'] is Map ? r['extractedMetadata'] as Map : const {};
    void put(TextEditingController c, String key) {
      final v = '${meta[key] ?? ''}'.trim();
      if (v.isNotEmpty) c.text = v;
    }

    HapticFeedback.mediumImpact();
    setState(() {
      _reading = false;
      _url = r['processedFileUrl'] as String?;
      _hash = r['fileHash'] as String?;
      _size = r['fileSize'] as String?;
      _words = meta['transcribedQuestions'] as String?;
      _paperText = r['paperText'] as String? ?? '';
      _drawings = PaperDrawing.list(r['drawings']);
      _paper = r['paper'] is Map ? Map<String, dynamic>.from(r['paper'] as Map) : null;
      _readTwice = r['readTwice'] != false;
      put(_code, 'courseCode');
      put(_title, 'courseTitle');
      put(_faculty, 'faculty');
      put(_department, 'department');
      put(_session, 'sessionYear');
      put(_about, 'summary');
      if (paperLevels.contains(meta['level'])) _level = meta['level'] as String;
      if (semesters.contains(meta['semester'])) _semester = meta['semester'] as String;
      if (paperTypes.containsKey(meta['materialType'])) _type = meta['materialType'] as String;
      // Details the AI couldn't find come from the form, so the paper has to be made again with them
      _madeFrom = (r['missing'] as List? ?? const []).isEmpty ? _now : '';
      _said = _paperText.isNotEmpty
          ? 'The AI typed out the questions. Check them against your photo.'
          : r['aiRead'] == true
              ? 'Read and stamped. Check the details below.'
              : "The AI couldn't read this one. Fill in the details below.";
    });
  }

  /// The AI didn't answer: try again with the same photos, or go on with the photos as they are.
  Future<void> _askAgain(String message, {int wait = 0}) async {
    final again = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text("The AI didn't answer"),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          if (_photos.isNotEmpty) TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Send the photo instead')),
          WaitButton(seconds: wait, label: 'Try again', onPressed: () => Navigator.pop(c, true)),
        ],
      ),
    );
    if (!mounted) return;
    if (again == null) return _drop();
    return _process(name: _fileName, pdf: _pdf, photos: _photos, cleaned: true, photoOnly: !again);
  }

  /// Some pages aren't clear: only those are photographed again, the others are kept.
  Future<void> _retake(List<int> pages, String message, {required bool photoOnly}) async {
    final next = [..._photos], left = [for (final p in pages) if (p >= 1 && p <= next.length) p];
    if (left.isEmpty) return _drop();
    final all = left.length == next.length;
    while (left.isNotEmpty) {
      final page = left.first;
      final from = await showDialog<ImageSource>(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          title: Text(next.length == 1 ? 'Take a clearer photo' : 'Take page $page again'),
          content: Text(all ? message : '$message\n\nYour other pages are fine and stay here.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(c, ImageSource.gallery), child: const Text('Choose a photo')),
            FilledButton(onPressed: () => Navigator.pop(c, ImageSource.camera), child: Text(next.length == 1 ? 'Take it again' : 'Take page $page')),
          ],
        ),
      );
      if (!mounted) return;
      if (from == null) return _drop();
      try {
        final shot = await ImagePicker().pickImage(source: from, imageQuality: 92);
        if (shot == null) continue; // back from the camera: ask once more
        next[page - 1] = await cleanPhoto(await shot.readAsBytes());
        left.removeAt(0);
      } catch (_) {
        if (mounted) _say("That photo couldn't be opened. Try again.");
      }
      if (!mounted) return;
    }
    return _process(name: _fileName, photos: next, cleaned: true, photoOnly: photoOnly);
  }

  /// Plaza already has this paper.
  Future<void> _known(Map<String, dynamic> r) async {
    final id = r['existingMaterial'] is Map ? (r['existingMaterial'] as Map)['id'] : null;
    _drop();
    final open = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Plaza already has this'),
        content: Text(r['isWatermarkedByPlaza'] == true ? 'This paper came from Plaza, so there is no need to send it again.' : '${r['message'] ?? 'This paper is already here.'}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
          if (id is String) FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Open it')),
        ],
      ),
    );
    if (open == true && mounted) unawaited(context.push('/study/$id'));
  }

  Future<void> _check() async {
    final done = await CheckPaperScreen.open(context, photos: _photos, text: _paperText, drawings: _drawings, readTwice: _readTwice, drawingsChecked: _checked);
    if (done == null || !mounted) return;
    setState(() {
      _paperText = done.text;
      _drawings = done.drawings;
      _checked = true;
      _said = 'Questions checked. Send it when the details are right.';
    });
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (!_has) return _say('Add the paper first');
    setState(() => _tried = true);
    if (!checkForm(_form)) return _say('Check the fields marked in red');
    if (_paperText.isNotEmpty && !_checked) return _check();
    setState(() => _sending = true);
    try {
      // Printed on the paper, so it is made again when the questions or details changed
      if (_paperText.isNotEmpty && _now != _madeFrom) {
        final r = await _call(remake: true);
        if (!mounted) return;
        if (r['success'] != true) return _say('${r['message'] ?? r['error'] ?? "The clean paper couldn't be made. Try again."}');
        _url = r['processedFileUrl'] as String?;
        _hash = r['fileHash'] as String?;
        _size = r['fileSize'] as String? ?? _size;
        _paperText = r['paperText'] as String? ?? _paperText;
        _drawings = PaperDrawing.list(r['drawings']);
        _paper = r['paper'] is Map ? Map<String, dynamic>.from(r['paper'] as Map) : null;
        _words = (r['extractedMetadata'] as Map?)?['transcribedQuestions'] as String? ?? _paperText;
        _madeFrom = _now;
      }
      if (_url == null && _pdf == null) return _say("This photo wasn't checked yet. Add it again, then send it.");
      final me = await ref.read(myProfileProvider.future);
      if (me == null) throw StateError('no profile');
      final repo = ref.read(studyProvider), stamped = _url != null, d = _details;
      _url ??= await repo.uploadPdf(_pdf!);
      await repo.send({
        'course_code': d['courseCode'],
        'course_title': d['courseTitle'],
        'faculty': d['faculty'],
        'department': d['department'],
        'level': _level,
        'semester': _semester,
        'session_year': d['sessionYear'],
        'material_type': _type,
        'campus_id': ref.read(campusProvider).id,
        'file_url': _url,
        'file_format': 'PDF',
        'file_size': _size ?? '${((_pdf?.length ?? 0) / 1048576).toStringAsFixed(1)} MB',
        'description': _about.text.trim(),
        'content_text': _words,
        'paper': _paper,
        'file_hash': _hash,
        'has_watermark': stamped,
        'is_verified': false, // an admin decides
        'uploader_id': me.id,
        'uploader_name': me.displayName,
        'uploader_role': 'Student',
      });
      ref.invalidate(myWaitingPapersProvider);
      if (!mounted) return;
      celebrate(context, 'Thank you!', color: PostKind.paper.pop);
      context.canPop() ? context.pop() : context.go('/study');
      _say('Thank you! An admin will check it, then everyone can study with it.');
    } catch (e) {
      if (!mounted) return;
      final said = e is FunctionException && e.details is Map ? (e.details as Map)['error'] : null;
      _say(said is String && (e as FunctionException).status < 500 ? said : postProblem(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _picker(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton.icon(onPressed: _snap, icon: const Icon(Icons.photo_camera_rounded), label: const Text('Snap the paper')),
        const SizedBox(height: 10),
        TwoUp(
          OutlinedButton.icon(onPressed: _pickPhotos, icon: const Icon(Icons.photo_library_outlined), label: const Text('Choose photos')),
          OutlinedButton.icon(onPressed: _pickPdf, icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('Choose a PDF')),
        ),
      ]);

  Widget _picked(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.plaza.sunken, borderRadius: PRadius.all(PRadius.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (_photos.isNotEmpty)
              ClipRRect(borderRadius: PRadius.all(6), child: Image.memory(_photos.first, width: 52, height: 68, fit: BoxFit.cover, cacheWidth: 160, excludeFromSemantics: true))
            else
              const Icon(Icons.picture_as_pdf_rounded, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_photos.isEmpty ? _fileName : _photos.length == 1 ? '1 page' : '${_photos.length} pages', style: context.text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(_reading ? 'Reading it. This can take a minute.' : _said ?? '', style: context.text.bodyMedium),
              ]),
            ),
            if (!_busy) IconButton(tooltip: 'Remove this paper', onPressed: _drop, icon: const Icon(Icons.close_rounded)),
          ]),
          if (_reading) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          if (!_reading && _paperText.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton.tonal(onPressed: _sending ? null : _check, child: Text(_checked ? 'Look at the questions again' : 'Check the questions'))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    String? need(String? v) => (v ?? '').trim().isEmpty ? 'Fill this in' : null;
    final ready = _has && !_reading;
    return LeaveGuard(
      busy: _sending,
      changed: () => _has,
      child: PostScaffold(
        kind: PostKind.paper,
        title: 'Add a paper',
        onClose: () => context.canPop() ? Navigator.maybePop(context) : context.go('/study'),
        sign: ListenableBuilder(listenable: Listenable.merge([_code, _title, _session]), builder: (_, _) => PaperSheet(code: _code.text, title: _title.text, year: _session.text)),
        bar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: SizedBox(width: double.infinity, child: FilledButton(onPressed: ready && !_busy ? _send : null, child: Text(_sending ? 'Sending…' : _paperText.isNotEmpty && !_checked ? 'Check the questions' : 'Send it'))),
          ),
        ),
        form: Form(
          key: _form,
          autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: AbsorbPointer(
            absorbing: _sending,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PostSection('The paper', sub: 'Lay it flat in good light, one photo for each page. Blurry photos are refused.', children: [_has ? _picked(context) : _picker(context)]),
              if (ready) ...[
                PostSection('Course', children: [
                  TwoUp(
                    TextFormField(
                      controller: _code,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'Course code', hintText: 'CSC 201'),
                      validator: (v) => RegExp(r'^[A-Za-z]{2,4}\s*\d{3}[A-Za-z]?$').hasMatch((v ?? '').trim()) ? null : 'Like CSC 201',
                    ),
                    TextFormField(
                      controller: _session,
                      keyboardType: TextInputType.datetime,
                      decoration: const InputDecoration(labelText: 'Session', hintText: '2024/2025'),
                      validator: (v) => RegExp(r'^20\d\d/20\d\d$').hasMatch((v ?? '').trim()) ? null : 'Like 2024/2025',
                    ),
                  ),
                  TextFormField(controller: _title, maxLength: 120, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Course title'), validator: need),
                  TwoUp(
                    TextFormField(controller: _faculty, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Faculty'), validator: need),
                    TextFormField(controller: _department, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Department'), validator: need),
                  ),
                ]),
                PostSection('Kind', children: [
                  Choices(options: paperTypes, isOn: (k) => k == _type, onPick: (k) => setState(() => _type = k)),
                  Choices(label: 'Semester', options: {for (final s in semesters) s: s.replaceAll(' Semester', '')}, isOn: (k) => k == _semester, onPick: (k) => setState(() => _semester = k)),
                  Choices(label: 'Level', options: {for (final l in paperLevels) l: l.replaceAll(' Level', '')}, isOn: (k) => k == _level, onPick: (k) => setState(() => _level = k)),
                  TextFormField(controller: _about, minLines: 2, maxLines: 5, maxLength: 1000, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Anything to add? (optional)', alignLabelWithHint: true)),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A button that counts down first, when the AI needs a moment.
class WaitButton extends StatefulWidget {
  const WaitButton({super.key, required this.seconds, required this.label, required this.onPressed});
  final int seconds;
  final String label;
  final VoidCallback onPressed;
  @override
  State<WaitButton> createState() => _WaitButtonState();
}

class _WaitButtonState extends State<WaitButton> {
  late int _left = widget.seconds;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (_left > 0) {
      _tick = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_left <= 1) t.cancel();
        setState(() => _left--);
      });
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FilledButton(onPressed: _left > 0 ? null : widget.onPressed, child: Text(_left > 0 ? '${widget.label} in $_left s' : widget.label));
}
