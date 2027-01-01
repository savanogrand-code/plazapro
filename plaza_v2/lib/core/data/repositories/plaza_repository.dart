import 'dart:typed_data';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../config/env.dart';
import '../../feed.dart' show feedPage;
import '../../seen.dart' show Rows;
import '../../widgets/post_filter.dart' show PostFilter, noFilter;
import '../models/models.dart';
import '../models/offer.dart';
import '../models/post_check.dart';
import '../models/review.dart';
import 'cloudinary_uploader.dart';

/// Where post photos are kept, by kind of post.
enum PhotoFolder { marketplace, listings, roommates, events, services, food }

typedef Shop = ({String id, String? link, bool whatsapp});
typedef MyShop = ({String? link, String? whatsapp, bool on, int opened});

/// Single data gateway for Phase 1. Every query is scoped to the campus and
/// relies on the RLS policies already live on the server.
class PlazaRepository {
  PlazaRepository(this._db, this.campusId);
  final SupabaseClient _db;

  /// The campus being looked at. New posts go to the poster's own campus.
  final String campusId;
  Future<String> _homeCampus() async => (await profile(uid!))?.campusId ?? campusId;

  String? get uid => _db.auth.currentUser?.id;

  // ── Profiles ────────────────────────────────────────────
  /// Columns anyone may read (see supabase/privacy_policies.sql). Private
  /// ones (phone, email, KYC links…) come only from get_my_profile().
  static const publicProfileCols =
      'id,full_name,avatar_url,bio,faculty,department,level,role,campus_id,is_verified,verification_status,created_at';

  Future<Profile?> profile(String id) async {
    if (id == uid) {
      final rows = await _db.rpc('get_my_profile') as List;
      return rows.isEmpty ? null : Profile.fromJson(Map<String, dynamic>.from(rows.first as Map));
    }
    final row = await _db.from('profiles').select(publicProfileCols).eq('id', id).maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  Future<Rows> people(Iterable<String> ids) async {
    final unique = ids.toSet().toList();
    return unique.isEmpty ? const [] : await _db.from('profiles').select(publicProfileCols).inFilter('id', unique).order('id');
  }

  Future<Map<String, Profile>> profiles(Iterable<String> ids) async => {for (final r in await people(ids)) r['id'] as String: Profile.fromJson(r)};

  Future<void> updateProfile(Map<String, dynamic> patch) async {
    await _db.from('profiles').update(patch).eq('id', uid!);
  }

  // ── Housing ─────────────────────────────────────────────
  /// One page of open lodges. Searching goes through the server, which forgives small spelling mistakes (stage2.sql).
  Future<Rows> housing({String? category, bool verifiedOnly = false, bool takeover = false, String query = '', PostFilter filter = noFilter, int from = 0, int limit = feedPage}) {
    final search = query.trim().isNotEmpty || filter.area.isNotEmpty;
    var q = search
        ? _db.rpc<PostgrestList>('housing_search', params: {'p_campus': campusId, 'p_words': query, 'p_area': filter.area}, get: true)
        : _db.from('listings').select().eq('campus_id', campusId).eq('status', 'active');
    if (category != null) q = category == 'apartment' ? q.inFilter('category', ['apartment', 'flat']) : q.eq('category', category);
    if (verifiedOnly) q = q.eq('is_verified', true);
    if (takeover) q = q.not('takeover_until', 'is', null);
    if (filter.min != null) q = q.gte('rent_amount', filter.min!);
    if (filter.max != null) q = q.lte('rent_amount', filter.max!);
    return _page(q, search, from, limit);
  }

  /// The server already sorts search results: best match first. Everything else: running boosts (paid_rules.sql), then newest.
  Future<Rows> _page(PostgrestFilterBuilder<PostgrestList> q, bool sorted, int from, int limit) => sorted
      ? q.range(from, from + limit - 1)
      : q.order('boosted_at', ascending: false).order('created_at', ascending: false).order('id').range(from, from + limit - 1);

  Future<List<String>> searchAreas(String section) async =>
      (await _db.rpc('search_areas', params: {'p_campus': campusId, 'p_section': section}, get: true) as List).cast<String>();

  Future<HousingListing?> housingById(String id) async {
    final r = await _db.from('listings').select().eq('id', id).maybeSingle();
    return r == null ? null : HousingListing.fromJson(r);
  }

  Future<String> createHousing(Map<String, dynamic> data) async {
    final r = await _db
        .from('listings')
        .insert({...data, 'owner_id': uid, 'campus_id': await _homeCampus(), 'status': 'active'})
        .select('id')
        .single();
    return r['id'] as String;
  }

  // ── Marketplace ─────────────────────────────────────────
  Future<Rows> market({String? category, String query = '', PostFilter filter = noFilter, int from = 0, int limit = feedPage}) {
    final search = query.trim().isNotEmpty || filter.area.isNotEmpty;
    var q = search
        ? _db.rpc<PostgrestList>('market_search', params: {'p_campus': campusId, 'p_words': query, 'p_area': filter.area}, get: true)
        : _db.from('marketplace_listings').select().eq('campus_id', campusId).inFilter('status', ['active', 'sold']);
    if (category != null) q = q.inFilter('category', {category, ...?_alsoCalled[category]}.toList());
    if (filter.condition != null) q = q.eq('condition', filter.condition!);
    if (filter.min != null) q = q.gte('price', filter.min!);
    if (filter.max != null) q = q.lte('price', filter.max!);
    return _page(q, search, from, limit);
  }

  /// Names the first app gave to the same kinds of item.
  static const _alsoCalled = {'electronics': ['laptops', 'phones'], 'appliances': ['home_appliances']};

  Future<MarketItem?> marketById(String id) async {
    final r = await _db.from('marketplace_listings').select().eq('id', id).maybeSingle();
    return r == null ? null : MarketItem.fromJson(r);
  }

  Future<String> createMarketItem(Map<String, dynamic> data) async {
    final r = await _db
        .from('marketplace_listings')
        .insert({...data, 'seller_id': uid, 'campus_id': await _homeCampus(), 'status': 'active'})
        .select('id')
        .single();
    return r['id'] as String;
  }

  // ── Your own posts ──────────────────────────────────────
  /// Saves changes to one of your posts. Fails when nothing was saved, e.g. it was deleted meanwhile.
  Future<void> updateListing(ListingKind kind, String id, Map<String, dynamic> data) =>
      _db.from(kind == ListingKind.housing ? 'listings' : 'marketplace_listings').update(data).eq('id', id).select('id').single();

  Future<Map<String, Rows>> myListings() async {
    final (h, m) = await (
      _db.from('listings').select().eq('owner_id', uid!).order('created_at', ascending: false),
      _db.from('marketplace_listings').select().eq('seller_id', uid!).order('created_at', ascending: false),
    ).wait;
    return {'housing': h, 'market': m};
  }

  /// Someone's listings that are open now, on any campus.
  Future<List<Listing>> activeListingsOf(String id) async {
    final (h, m) = await (
      _db.from('listings').select().eq('owner_id', id).eq('status', 'active'),
      _db.from('marketplace_listings').select().eq('seller_id', id).eq('status', 'active'),
    ).wait;
    return <Listing>[...h.map(HousingListing.fromJson), ...m.map(MarketItem.fromJson)]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Whose shop [linkOrId] is, and whether they take WhatsApp messages. Never their number.
  Future<Shop?> shop(String linkOrId) async {
    final r = await _db.rpc('shop', params: {'p': linkOrId});
    return r is Map ? (id: '${r['id']}', link: r['link'] as String?, whatsapp: r['whatsapp'] == true) : null;
  }

  Future<MyShop> myShop() async {
    final r = await _db.rpc('my_shop');
    final m = r is Map ? r : const {};
    return (link: m['link'] as String?, whatsapp: m['whatsapp'] as String?, on: m['on'] == true, opened: (m['opened'] as num?)?.toInt() ?? 0);
  }

  Future<String> setShopLink(String link) async => await _db.rpc('set_shop_link', params: {'p_link': link}) as String;
  Future<void> setShopWhatsapp(String? number, bool on) => _db.rpc('set_shop_whatsapp', params: {'p_number': number, 'p_on': on});

  /// The number of someone who takes WhatsApp messages. The server counts these, so only ask when a person wants to write.
  Future<String> openWhatsapp(String user, {String? post}) async => await _db.rpc('open_whatsapp', params: {'p_user': user, 'p_post': post}) as String;

  /// Reviews of someone from completed deals. A few older ones have no deal behind them, so they don't count.
  Future<List<Review>> dealReviewsOf(String id) async {
    final rows = await _db
        .from('reviews')
        .select('id,reviewer_id,rating,comment,created_at')
        .eq('reviewee_id', id)
        .not('deal_id', 'is', null)
        .order('created_at', ascending: false);
    return rows.map(Review.fromJson).toList();
  }

  // ── Blocking ────────────────────────────────────────────
  /// The people I blocked. The server also stops messages both ways.
  Future<Rows> blocked() => _db.from('blocked_users').select('blocked_id').eq('blocker_id', uid!).order('blocked_id');

  Future<void> setBlocked(String person, bool on) => _db.rpc('block_person', params: {'p_person': person, 'p_on': on});

  // ── "Still available?" ──────────────────────────────────
  Future<List<PostCheck>> postChecks() async {
    if (uid == null) return [];
    final rows = await _db.rpc('my_post_checks') as List;
    return rows.map((r) => PostCheck.fromJson(Map<String, dynamic>.from(r as Map))).toList();
  }

  Future<void> answerPostCheck(PostCheck p, bool here) => _db.rpc('answer_post_check', params: {'p_section': p.section, 'p_id': p.id, 'p_here': here});

  // ── Deleting the account ────────────────────────────────
  /// Why it can't be deleted yet, or null.
  Future<String?> deleteProblem() async {
    final r = await _db.rpc('delete_problem');
    final row = r is List ? r.firstOrNull : r;
    return (row as Map?)?['message'] as String?;
  }

  Future<void> deleteAccount(String word) => _db.rpc('delete_my_account', params: {'p_word': word});

  // ── Favorites ───────────────────────────────────────────
  Future<Rows> favorites() => _db.from('favorites').select('listing_id, listing_type').eq('user_id', uid!).order('listing_id');

  Future<void> setFavorite(Listing l, bool on) async {
    final type = l.kind.name;
    if (on) {
      await _db.from('favorites').insert({'user_id': uid, 'listing_id': l.id, 'listing_type': type});
    } else {
      await _db.from('favorites').delete().eq('user_id', uid!).eq('listing_id', l.id).eq('listing_type', type);
    }
  }

  Future<Map<String, Rows>> favoriteListings() async {
    final favs = (await favorites()).map(Favorite.fromJson);
    Future<Rows> rows(String table, String type) async {
      final ids = [for (final f in favs) if (f.listingType == type) f.listingId];
      return ids.isEmpty ? const [] : await _db.from(table).select().inFilter('id', ids).order('id');
    }

    final (h, m) = await (rows('listings', 'housing'), rows('marketplace_listings', 'marketplace')).wait;
    return {'housing': h, 'market': m};
  }

  // ── Chat ────────────────────────────────────────────────
  Stream<List<Conversation>> conversations() {
    final me = uid!;
    return _db.from('conversations').stream(primaryKey: ['id']).map((rows) {
      final list = rows
          .where((r) => r['participant_1'] == me || r['participant_2'] == me)
          .map(Conversation.fromJson)
          .toList()
        ..sort((a, b) => b.sortKey.compareTo(a.sortKey));
      return list;
    });
  }

  Stream<List<Message>> messages(String conversationId) => _db
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversationId)
      .order('created_at', ascending: true) // oldest first; the default is newest first
      .map((rows) => rows.map(Message.fromJson).toList());

  Future<Conversation> openConversation({required Listing listing}) async {
    final me = uid!;
    final other = listing.ownerId;
    final existing = await _db
        .from('conversations')
        .select()
        .or('and(participant_1.eq.$me,participant_2.eq.$other),and(participant_1.eq.$other,participant_2.eq.$me)')
        .limit(1)
        .maybeSingle();
    if (existing != null) {
      await _db.from('conversations').update({
        'listing_id': listing.id,
        'listing_type': listing.kind.name,
      }).eq('id', existing['id']);
      return Conversation.fromJson({...existing, 'listing_id': listing.id, 'listing_type': listing.kind.name});
    }
    final sorted = [me, other]..sort();
    final row = await _db
        .from('conversations')
        .insert({
          'listing_id': listing.id,
          'listing_type': listing.kind.name,
          'participant_1': sorted[0],
          'participant_2': sorted[1],
        })
        .select()
        .single();
    return Conversation.fromJson(row);
  }

  Future<Conversation?> conversationById(String id) async {
    final r = await _db.from('conversations').select().eq('id', id).maybeSingle();
    return r == null ? null : Conversation.fromJson(r);
  }

  Future<void> send(String conversationId, String text, {String? replyTo}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    await _db.from('messages').insert({'conversation_id': conversationId, 'sender_id': uid, 'content': clean, 'reply_to': ?replyTo});
    await _db.from('conversations').update({
      'last_message_text': clean,
      'last_message_sender_id': uid,
      'last_message_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', conversationId);
  }

  /// A message made by one of the app's own tools. The same [id] can be sent again after a lost connection without appearing twice.
  Future<void> sendOnce(String conversationId, String id, String content) async {
    try {
      await _db.from('messages').insert({'id': id, 'conversation_id': conversationId, 'sender_id': uid, 'content': content});
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow; // it did arrive the first time
    }
  }

  /// Puts a picture or voice note in the private `chat-media` folder of this chat, and returns the message for it. Only the two people can open it.
  Future<String> uploadChatFile(String conversationId, String id, Uint8List bytes, String ending) async {
    final path = '$conversationId/$id.$ending';
    final type = switch (ending) { 'jpg' => 'image/jpeg', 'webm' => 'audio/webm', _ => 'audio/mp4' };
    try {
      await _db.storage.from('chat-media').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: type));
    } on StorageException catch (e) {
      if (e.statusCode != '409' && !e.message.contains('already exists')) rethrow; // it did arrive the first time
    }
    return '[${ending == 'jpg' ? 'MEDIA' : 'AUDIO'}:${Env.supabaseUrl}/storage/v1/object/chat-media/$path]';
  }

  /// How many messages wait in each chat.
  Future<Map<String, int>> unreadByChat() async {
    final r = await _db.rpc('my_unread');
    return {if (r is Map) for (final e in r.entries) '${e.key}': (e.value as num).toInt()};
  }

  // ── Offers and phone numbers (stage2.sql). The server checks who may do what.
  Stream<List<Offer>> offers(String conversationId) => _db
      .from('offers')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversationId)
      .order('created_at', ascending: true)
      .map((rows) => rows.map(Offer.fromJson).toList());

  Future<void> makeOffer(String conversationId, int amount) => _db.rpc('make_offer', params: {'p_conversation': conversationId, 'p_amount': amount});
  Future<void> answerOffer(String offer, bool yes) => _db.rpc('answer_offer', params: {'p_offer': offer, 'p_yes': yes});
  Future<void> withdrawOffer(String offer) => _db.rpc('withdraw_offer', params: {'p_offer': offer});

  Future<ChatNumbers> chatNumbers(String conversationId) async {
    final r = await _db.rpc('chat_numbers', params: {'p_conversation': conversationId}) as Map?;
    return (mine: r?['mine'] == true, theirs: r?['theirs'] as String?);
  }

  Future<void> shareNumber(String conversationId, bool on) => _db.rpc('share_number', params: {'p_conversation': conversationId, 'p_on': on});

  /// Busy places on campus that are good for meeting.
  Future<List<String>> meetupSpots() async {
    final r = await _db.from('campuses').select('meetup_spots').eq('id', campusId).maybeSingle();
    return [for (final s in r?['meetup_spots'] as List? ?? const []) if (s is String && s.trim().isNotEmpty) s.trim()];
  }

  Future<void> markRead(String conversationId) async {
    await _db.from('messages').update({'is_read': true}).eq('conversation_id', conversationId).neq('sender_id', uid!).eq('is_read', false);
    // The alert about it has done its job too
    await _db.from('notifications').update({'is_read': true}).eq('user_id', uid!).eq('type', 'chat').eq('is_read', false).eq('data->>conversation_id', conversationId);
  }

  /// Works only for people in the chat; the storage rules decide.
  Future<String> chatFileLink(String path) => _db.storage.from('chat-media').createSignedUrl(path, 3600);

  // ── Storage ─────────────────────────────────────────────
  /// Post photos, already made ready by preparePhoto. They go to Cloudinary, or to our own
  /// storage when Cloudinary can't be reached.
  Future<String> uploadPhoto(Uint8List jpeg, {required PhotoFolder folder}) async {
    final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    final cdn = await CloudinaryUploader.uploadImage(jpeg, fileName: name, folder: 'plaza/${folder.name}');
    if (cdn != null) return cdn;
    final bucket = _db.storage.from(folder == PhotoFolder.marketplace ? 'marketplace-photos' : 'listing-photos');
    await bucket.uploadBinary('$uid/$name', jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    return bucket.getPublicUrl('$uid/$name');
  }

  Future<String> uploadTour(XFile video, void Function(double) progress) async {
    final cdn = await CloudinaryUploader.uploadVideo(video, progress: progress);
    if (cdn != null) return cdn;
    // Our own storage only takes MP4, up to 50 MB
    if (!video.name.toLowerCase().endsWith('.mp4') || await video.length() > 50 * 1024 * 1024) throw Exception('video not sent');
    final bucket = _db.storage.from('listing-videos'), key = '$uid/${DateTime.now().microsecondsSinceEpoch}.mp4';
    await bucket.uploadBinary(key, await video.readAsBytes(), fileOptions: const FileOptions(contentType: 'video/mp4'));
    return bucket.getPublicUrl(key);
  }

  Future<void> uploadAvatar(Uint8List jpeg) async {
    final key = '$uid-${DateTime.now().millisecondsSinceEpoch}.jpg';
    final bucket = _db.storage.from('avatars');
    await bucket.uploadBinary(key, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    await _db.from('profiles').update({'avatar_url': bucket.getPublicUrl(key)}).eq('id', uid!);
  }

  // ── Verification (KYC) ──────────────────────────────────
  /// Uploads to the private `verification-docs` bucket and returns the
  /// object path. Admins view it through short-lived signed URLs.
  Future<String> uploadKycDocument(String docType, Uint8List jpeg) async {
    final key = '$uid/$docType-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _db.storage.from('verification-docs').uploadBinary(key, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    return key;
  }

  Future<KycSubmission?> myKyc() async {
    if (uid == null) return null;
    try {
      final r = await _db.from('user_kyc').select().eq('user_id', uid!).maybeSingle();
      return r == null ? null : KycSubmission.fromJson(r);
    } catch (_) {
      return null; // table unreadable under RLS: fall back to profile status
    }
  }

  Future<void> submitKyc(Map<String, String> fields) async {
    await _db.from('user_kyc').upsert({
      'user_id': uid,
      'status': 'pending',
      'submitted_at': DateTime.now().toUtc().toIso8601String(),
      ...fields,
    });
    // Photos from earlier tries aren't needed any more. The database keeps the ones in review.
    try {
      final bucket = _db.storage.from('verification-docs');
      final old = [for (final f in await bucket.list(path: uid)) '$uid/${f.name}']..removeWhere(fields.values.contains);
      if (old.isNotEmpty) await bucket.remove(old);
    } catch (_) {}
  }
}
