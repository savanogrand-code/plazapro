import '../../core/feed.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/campus.dart';
import '../../core/config/env.dart';
import '../../core/providers.dart';
import 'exam_text.dart';
import 'offline.dart' as offline;

const paperTypes = {'pastQuestion': 'Past questions', 'handout': 'Handouts', 'summary': 'Summaries', 'textbook': 'Textbooks'};
const paperLevels = ['100 Level', '200 Level', '300 Level', '400 Level', '500 Level', '600 Level'];
const semesters = ['First Semester', 'Second Semester'];

String paperType(String? raw) => switch (raw?.toLowerCase()) {
      'handout' => 'handout',
      'summary' => 'summary',
      'textbook' => 'textbook',
      _ => 'pastQuestion', // also "past_question", as the first app wrote it
    };

class StudyPaper {
  StudyPaper.fromJson(this.row)
      : id = row['id'] as String,
        code = row['course_code'] as String? ?? '',
        title = row['course_title'] as String? ?? '',
        department = row['department'] as String? ?? '',
        level = row['level'] as String? ?? '',
        type = paperType(row['material_type'] as String?),
        session = row['session_year'] as String? ?? '',
        semester = row['semester'] as String? ?? '',
        about = row['description'] as String? ?? '',
        words = (row['content_text'] as String? ?? '').trim(),
        url = row['file_url'] as String? ?? '',
        uploaderId = row['uploader_id'] as String?,
        verified = row['is_verified'] == true,
        helped = (row['upvote_count'] as num?)?.toInt() ?? 0;

  final Map<String, dynamic> row;
  final String id, code, title, department, level, type, session, semester, about, words, url;
  final String? uploaderId;
  final bool verified;
  final int helped;

  /// "2024/2025 · First Semester", without saying the semester twice.
  String get when => [session.replaceAll(' Session', ''), if (!session.contains('Semester')) semester].where((s) => s.isNotEmpty).join(' · ');

  /// Only files in our own storage are opened. Anyone can send a paper in, so its link isn't trusted.
  bool get hasFile => isOurFile(url);
}

bool isOurFile(String url) {
  final u = Uri.tryParse(url), home = Uri.parse(Env.supabaseUrl);
  return u != null && u.scheme == 'https' && u.host == home.host && u.path.startsWith('/storage/v1/object/public/academic-') && !u.path.contains('..');
}

typedef PaperQuery = ({String? type, String? level, String text});

/// Everything but the paper's own words: a typed paper can be long, and a list doesn't show them.
const _listCols = 'id,course_code,course_title,department,level,material_type,session_year,semester,description,file_url,uploader_id,is_verified,upvote_count,created_at';

final papersProvider = AsyncNotifierProvider.autoDispose.family<FeedNotifier<StudyPaper>, Feed<StudyPaper>, PaperQuery>((q) => FeedNotifier((ref) {
      final campus = ref.watch(campusProvider.select((c) => c.id));
      final db = ref.watch(supabaseProvider);
      final words = q.text.replaceAll(RegExp(r'[^\w\s&-]'), ' ').trim();
      return (name: words.isEmpty ? 'papers.$campus.${q.type ?? 'all'}.${q.level ?? 'all'}' : null, rows: (from) {
        // General courses are the same everywhere, so every campus sees them
        var find = db.from('academic_materials').select(_listCols).eq('is_verified', true).or('campus_id.eq.$campus,course_code.ilike.GST%,faculty.ilike.General%');
        if (q.type != null) find = find.inFilter('material_type', [q.type!, if (q.type == 'pastQuestion') 'past_question']);
        if (q.level != null) find = find.eq('level', q.level!);
        if (words.isNotEmpty) {
          // "csc201" finds "CSC 201"
          final code = words.replaceAllMapped(RegExp(r'^([A-Za-z]{2,4})\s*(\d{1,3})$'), (m) => '${m[1]} ${m[2]}');
          find = find.or('course_code.ilike.%$code%,course_title.ilike.%$words%,department.ilike.%$words%');
        }
        return find.order('created_at', ascending: false).order('id').range(from, from + feedPage - 1);
      });
    }, read: StudyPaper.fromJson, id: (p) => p.id, owner: (_) => null));

/// Papers this person sent in that an admin hasn't approved yet.
final myWaitingPapersProvider = FutureProvider.autoDispose<List<StudyPaper>>((ref) async {
  final me = ref.watch(currentUserIdProvider);
  if (me == null) return const [];
  final rows = await ref.watch(supabaseProvider).from('academic_materials').select().eq('uploader_id', me).eq('is_verified', false).order('created_at', ascending: false).limit(50);
  return rows.map(StudyPaper.fromJson).toList();
});

final savedPapersProvider = FutureProvider.autoDispose<List<StudyPaper>>((ref) async => (await offline.savedPapers()).map(StudyPaper.fromJson).toList());

/// The paper, or the copy on this phone when there is no connection.
final paperProvider = FutureProvider.autoDispose.family<StudyPaper?, String>((ref, id) async {
  try {
    final r = await ref.watch(supabaseProvider).from('academic_materials').select().eq('id', id).maybeSingle().timeout(const Duration(seconds: 12));
    return r == null ? null : StudyPaper.fromJson(r);
  } catch (_) {
    final saved = (await offline.savedPapers()).where((r) => r['id'] == id).firstOrNull;
    if (saved == null) rethrow;
    return StudyPaper.fromJson(saved);
  }
});

final pdfProvider = FutureProvider.autoDispose.family<Uint8List, String>((ref, id) async {
  final saved = await offline.savedPdf(id);
  if (saved != null) return saved;
  final paper = await ref.watch(paperProvider(id).future);
  if (paper == null || !paper.hasFile) throw StateError('no file');
  final r = await http.get(Uri.parse(paper.url)).timeout(const Duration(seconds: 60));
  if (r.statusCode != 200) throw StateError('file ${r.statusCode}');
  return r.bodyBytes;
});

final studyProvider = Provider((ref) => StudyRepo(ref.watch(supabaseProvider)));

class StudyRepo {
  StudyRepo(this._db);
  final SupabaseClient _db;

  /// Has the server check, read and stamp a paper. See process-academic-material for what comes back.
  Future<Map<String, dynamic>> process({
    required String fileName,
    required List<Uint8List> pages,
    required bool pdf,
    required String name,
    required String campus,
    bool photoOnly = false, // stamp the photos without typing them out, when the AI doesn't answer
    String? paperText, // the questions as a person corrected them; the paper is then made from these
    Map<String, String> details = const {},
    List<PaperDrawing> drawings = const [],
  }) async {
    final res = await _db.functions.invoke('process-academic-material', body: {
      'fileName': fileName,
      'fileBase64': base64Encode(pages.first),
      'fileType': pdf ? 'application/pdf' : 'image/jpeg',
      'uploaderName': name,
      'uploaderId': _db.auth.currentUser?.id,
      'campusId': campus,
      if (pages.length > 1) 'extraPages': [for (final p in pages.skip(1)) base64Encode(p)],
      if (photoOnly) 'photoOnly': true,
      'typeOut': true,
      if (paperText != null) ...{'paperText': paperText, 'details': details, 'drawings': [for (final d in drawings) d.toJson()]},
    });
    return res.data is Map ? Map<String, dynamic>.from(res.data as Map) : {};
  }

  Future<String> uploadPdf(Uint8List bytes) async {
    final path = '${_db.auth.currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}.pdf';
    await _db.storage.from('academic-docs').uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'application/pdf'));
    return _db.storage.from('academic-docs').getPublicUrl(path);
  }

  Future<void> send(Map<String, dynamic> row) => _db.from('academic_materials').insert(row);

  /// Counts are nice to have, so a failure is ignored.
  Future<void> count(String what, String id) async {
    try {
      await _db.rpc('increment_material_$what', params: {'material_id': id});
    } catch (_) {}
  }

  Future<String> explain(StudyPaper p, String question, String mode, String campus) async {
    final res = await _db.functions.invoke('process-academic-material', body: {
      'action': 'solve-question',
      'courseCode': p.code,
      'courseTitle': p.title,
      'question': question.length > 6000 ? question.substring(0, 6000) : question,
      'mode': mode,
      'campusId': campus,
    }).timeout(const Duration(seconds: 90));
    final text = res.data is Map ? (res.data as Map)['explanation'] : null;
    if (text is! String || text.trim().isEmpty) throw StateError('no answer');
    return text;
  }
}
