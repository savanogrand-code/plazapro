import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/env.dart';
import '../../core/feed.dart';
import '../../core/providers.dart';
import '../../core/seen.dart' show Rows;
import '../../core/utils/format.dart';
import '../../core/widgets/post_filter.dart';

/// Something a person is looking for (come_back.sql).
class Wanted {
  Wanted.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        section = j['section'] as String? ?? 'market',
        what = j['what'] as String? ?? '',
        area = j['area'] as String? ?? '',
        note = j['note'] as String? ?? '',
        maxPrice = (j['max_price'] as num?)?.toInt(),
        state = j['state'] as String? ?? 'live',
        userId = j['user_id'] as String? ?? '',
        name = j['name'] as String? ?? 'Plaza member',
        photo = j['photo'] as String?,
        verified = j['verified'] == true,
        answers = (j['answers'] as num?)?.toInt() ?? 0,
        answered = j['answered'] == true,
        chat = j['chat'] as String?,
        createdAt = DateTime.tryParse('${j['created_at']}') ?? DateTime.now(),
        expiresAt = DateTime.tryParse('${j['expires_at']}') ?? DateTime.now();

  final String id, section, what, area, note, state, userId, name;
  final String? photo, chat;
  final int? maxPrice;
  final bool verified, answered;
  final int answers;
  final DateTime createdAt, expiresAt;

  bool get live => state == 'live';
  String get price => maxPrice == null ? 'Any price' : 'Up to ${naira(maxPrice!)}';
  int get daysLeft => expiresAt.difference(DateTime.now()).inDays + 1;

  /// The form again, with the same things filled in.
  String get again => askPath(section: section, what: what, area: area, max: maxPrice, note: note);
}

String askPath({required String section, String what = '', String area = '', int? max, String note = ''}) => Uri(path: '/wanted/new', queryParameters: {
      'section': section,
      if (what.trim().isNotEmpty) 'what': what.trim(),
      if (area.trim().isNotEmpty) 'area': area.trim(),
      if (max != null) 'max': '$max',
      if (note.isNotEmpty) 'note': note,
    }).toString();

/// What people can look for. Services stay in the Android app.
const wantedSections = {'market': 'Something to buy', 'housing': 'A place to stay', if (!Env.lite) 'services': 'Someone to help'};

typedef WantedQuery = ({String? section, String words});
const WantedQuery allWanted = (section: null, words: '');

final wantedFeedProvider = AsyncNotifierProvider.family<FeedNotifier<Wanted>, Feed<Wanted>, WantedQuery>((q) => FeedNotifier((ref) {
      final repo = ref.watch(repoProvider);
      ref.watch(currentUserIdProvider);
      return (
        name: q == allWanted ? 'wanted.${repo.campusId}' : null,
        rows: (from) => wantedRows(ref, repo.campusId, q, from),
      );
    }, read: Wanted.fromJson, id: (w) => w.id, owner: (w) => w.userId));

Future<Rows> wantedRows(Ref ref, String campus, WantedQuery q, int from) async {
  final r = await ref.read(supabaseProvider).rpc('wanted', params: {'p_campus': campus, 'p_section': ?q.section, 'p_words': q.words, 'p_from': from, 'p_limit': feedPage}, get: true);
  return [for (final x in r as List) if (x is Map && (!Env.lite || x['section'] != 'services')) Map<String, dynamic>.from(x)];
}

/// Whether this server has wanted posts. Until it's known, nothing about them shows.
final wantedReadyProvider = Provider<bool>((ref) => ref.watch(wantedFeedProvider(allWanted)).hasValue);

final wantedByIdProvider = FutureProvider.autoDispose.family<Wanted?, String>((ref, id) async {
  ref.watch(currentUserIdProvider);
  final r = await ref.watch(supabaseProvider).rpc('wanted_one', params: {'p_id': id}, get: true);
  return r is Map ? Wanted.fromJson(Map<String, dynamic>.from(r)) : null;
});

final myWantedProvider = FutureProvider.autoDispose<List<Wanted>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  final r = await ref.watch(supabaseProvider).rpc('my_wanted', params: const {}, get: true) as List;
  return [for (final x in r) Wanted.fromJson(Map<String, dynamic>.from(x as Map))];
});

/// A search someone wants to hear about.
class SavedSearch {
  SavedSearch.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        campus = j['campus_id'] as String? ?? '',
        section = j['section'] as String? ?? 'market',
        words = j['words'] as String? ?? '',
        category = j['category'] as String?,
        filter = (min: (j['min_price'] as num?)?.toInt(), max: (j['max_price'] as num?)?.toInt(), area: j['area'] as String? ?? '', condition: j['condition'] as String?),
        fresh = (j['fresh'] as num?)?.toInt() ?? 0;

  final String id, campus, section, words;
  final String? category;
  final PostFilter filter;
  final int fresh;

  String get title => words.isNotEmpty ? words : category != null ? titleCase(category!) : filter.area.isNotEmpty ? filter.area : filter.condition != null ? titleCase(filter.condition!) : 'Any ${section == 'housing' ? 'place' : 'item'}';

  String get about => [
        switch (section) { 'housing' => 'Housing', 'services' => 'Services', _ => 'Market' },
        if (words.isNotEmpty && category != null) titleCase(category!),
        if (filter.area.isNotEmpty && (words.isNotEmpty || category != null)) filter.area,
        if (filter.condition != null && (words.isNotEmpty || category != null)) titleCase(filter.condition!),
        if (filter.min != null && filter.max != null) '${naira(filter.min!)} to ${naira(filter.max!)}' else if (filter.max != null) 'up to ${naira(filter.max!)}' else if (filter.min != null) 'from ${naira(filter.min!)}',
      ].join(' · ');

  bool same(Search s) =>
      section == s.section && words == _tidy(s.words) && category == s.category && filter.min == s.filter.min && filter.max == s.filter.max && filter.condition == s.filter.condition && filter.area.toLowerCase() == s.filter.area.trim().toLowerCase();
}

/// What is being looked at in a section right now.
typedef Search = ({String section, String words, String? category, PostFilter filter});
String _tidy(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

extension SearchInfo on Search {
  /// There is something to be told about.
  bool get isOne => words.trim().isNotEmpty || filter.count > 0 || category != null;
}

class SavedSearches extends AsyncNotifier<List<SavedSearch>> {
  @override
  Future<List<SavedSearch>> build() async {
    if (ref.watch(currentUserIdProvider) == null) return const [];
    final rows = await ref.watch(supabaseProvider).from('saved_searches').select().order('created_at', ascending: false);
    return rows.map(SavedSearch.fromJson).toList();
  }

  Future<void> add(Search s) async {
    final campus = ref.read(repoProvider).campusId;
    await ref.read(supabaseProvider).rpc('save_search', params: {
      'p_campus': campus, 'p_section': s.section, 'p_words': s.words, 'p_area': s.filter.area, //
      'p_category': s.category, 'p_condition': s.filter.condition, 'p_min': s.filter.min, 'p_max': s.filter.max,
    });
    ref.invalidateSelf();
    await future;
  }

  Future<void> remove(String id) async {
    await ref.read(supabaseProvider).from('saved_searches').delete().eq('id', id);
    ref.invalidateSelf();
    await future;
  }

  /// They've looked, so nothing in it is new any more.
  Future<void> seen(String id) async {
    await ref.read(supabaseProvider).from('saved_searches').update({'fresh': 0}).eq('id', id);
    if (ref.mounted) ref.invalidateSelf();
  }
}

final savedSearchesProvider = AsyncNotifierProvider<SavedSearches, List<SavedSearch>>(SavedSearches.new);

/// "Asked 2h ago", "Asked just now", "Asked on 3 Dec".
String askedWhen(DateTime t) {
  final s = timeAgo(t);
  return s == 'now' ? 'Asked just now' : s.contains(' ') ? 'Asked on $s' : 'Asked $s ago';
}

/// [all] with the ones that share a word with [what] first.
List<T> nearestFirst<T>(List<T> all, String what, String Function(T) title) {
  Set<String> words(String s) => {for (final w in s.toLowerCase().split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))) if (w.length > 2) w};
  final want = words(what);
  int shared(T x) => words(title(x)).intersection(want).length;
  final order = [for (final (i, x) in all.indexed) (x, shared(x), i)]..sort((a, b) => a.$2 != b.$2 ? b.$2 - a.$2 : a.$3 - b.$3);
  return [for (final o in order) o.$1];
}
