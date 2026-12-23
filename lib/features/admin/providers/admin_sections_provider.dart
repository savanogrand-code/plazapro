import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_campus_provider.dart';

/// The parts of Plaza an admin can control, in the order they are shown.
const sectionNames = {
  'market': 'Market',
  'housing': 'Housing',
  'roommates': 'Roommates',
  'events': 'Events',
  'services': 'Services',
  'food': 'Food & kitchens',
};
const paidSections = {'events', 'services'};

const statusNames = {'on': 'On', 'soon': 'Coming soon', 'testers': 'Testers only', 'off': 'Off'};
const seeNames = {'everyone': 'Everyone', 'signed_in': 'People who signed in', 'students': 'Students', 'verified': 'Verified people', 'chosen': 'Chosen people'};
const postNames = {
  'everyone': 'Everyone', //
  'students': 'Students',
  'verified': 'Verified people',
  'hosts': 'Verified hosts and landlords',
  'chosen': 'Chosen people',
  'admins': 'Admins only',
};
const approvalNames = {'none': 'No check', 'first': "A person's first post", 'every': 'Every post'};

class SectionRule {
  const SectionRule({required this.section, required this.status, required this.whoSee, required this.whoPost, required this.approval, this.dailyLimit, this.fee, this.mixed = false});

  factory SectionRule.fromJson(Map<String, dynamic> j, {bool mixed = false}) => SectionRule(
        section: j['section'] as String,
        status: j['status'] as String,
        whoSee: j['who_see'] as String,
        whoPost: j['who_post'] as String,
        approval: j['approval'] as String,
        dailyLimit: (j['daily_limit'] as num?)?.toInt(),
        fee: (j['fee'] as num?)?.toInt(),
        mixed: mixed,
      );

  final String section, status, whoSee, whoPost, approval;
  final int? dailyLimit, fee;

  /// "All campuses" is chosen and they don't all have the same settings.
  final bool mixed;

  bool get needsFee => paidSections.contains(section) && fee == null;
}

/// One rule for each section. For "All campuses", the first campus stands for all, marked when others differ.
List<SectionRule> rulesFrom(List<Map<String, dynamic>> rows) {
  String key(Map<String, dynamic> r) => [for (final f in ['status', 'who_see', 'who_post', 'approval', 'daily_limit', 'fee']) r[f]].join('|');
  return [
    for (final s in sectionNames.keys)
      if (rows.where((r) => r['section'] == s).toList() case final mine when mine.isNotEmpty)
        SectionRule.fromJson(mine.first, mixed: mine.map(key).toSet().length > 1),
  ];
}

final sectionRulesProvider = FutureProvider.autoDispose<List<SectionRule>>((ref) async {
  final rows = await Supabase.instance.client.from('sections').select().inCampus(ref.watch(adminCampusProvider)).order('campus_id', ascending: true);
  return rulesFrom(rows);
});

Future<void> saveSection(String? campusId, SectionRule r) => Supabase.instance.client.rpc('set_section', params: {
      'p_campus': campusId,
      'p_section': r.section,
      'p_status': r.status,
      'p_who_see': r.whoSee,
      'p_who_post': r.whoPost,
      'p_approval': r.approval,
      'p_daily_limit': r.dailyLimit,
      'p_fee': r.fee,
    });

/// Something a person posted that waits for an admin.
class WaitingPost {
  WaitingPost.fromJson(Map<String, dynamic> j)
      : section = j['section'] as String,
        id = j['id'] as String,
        title = j['title'] as String? ?? 'Untitled',
        ownerId = j['owner_id'] as String?,
        ownerName = j['owner_name'] as String?,
        ownerVerified = j['owner_verified'] == true,
        photo = j['photo'] as String?,
        about = j['about'] as String? ?? '',
        campusId = j['campus_id'] as String?,
        feePaid = (j['fee_paid'] as num?)?.toInt();
  final String section, id, title, about;
  final String? ownerId, ownerName, photo, campusId;
  final bool ownerVerified;
  final int? feePaid;
}

final waitingPostsProvider = FutureProvider.autoDispose<List<WaitingPost>>((ref) async {
  final rows = await Supabase.instance.client.rpc('waiting_posts', params: {'p_campus': ref.watch(adminCampusProvider)}) as List;
  return rows.cast<Map<String, dynamic>>().map(WaitingPost.fromJson).toList();
});

Future<void> reviewPost(WaitingPost p, {required bool approve, String? reason}) => Supabase.instance.client
    .rpc('review_post', params: {'p_section': p.section, 'p_post': p.id, 'p_approve': approve, 'p_reason': reason});

typedef SectionPerson = ({String userId, String name, String section, bool allowed});

final sectionPeopleProvider = FutureProvider.autoDispose<List<SectionPerson>>((ref) async {
  final rows = await Supabase.instance.client.from('section_people').select('user_id, section, access, profiles(full_name)').order('created_at');
  return [
    for (final r in rows)
      (
        userId: r['user_id'] as String,
        name: (r['profiles'] as Map?)?['full_name'] as String? ?? 'No name',
        section: r['section'] as String,
        allowed: r['access'] == 'allow',
      ),
  ];
});

/// 'allow', 'block', or null to go back to the normal rules.
Future<void> setSectionPerson(String userId, String section, String? access) =>
    Supabase.instance.client.rpc('set_section_person', params: {'p_user': userId, 'p_section': section, 'p_access': access});

Future<List<({String id, String name, String campus})>> findPeople(String name) async {
  final safe = name.replaceAll(RegExp(r'[%_\\,()]'), ' ').trim();
  final rows = await Supabase.instance.client.from('profiles').select('id, full_name, campus_id').ilike('full_name', '%$safe%').limit(8);
  return [for (final r in rows) (id: r['id'] as String, name: r['full_name'] as String? ?? 'No name', campus: (r['campus_id'] as String? ?? '').toUpperCase())];
}
