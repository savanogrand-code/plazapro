import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/providers/campus_provider.dart';
import '../../core/utils/currency_helper.dart';
import '../../shared/widgets/paystack_checkout_sheet.dart';
import '../auth/providers/auth_provider.dart';

/// What an admin has decided about one part of Plaza on this campus, for the person using the app.
/// The database enforces it; this is only so the app can say so before someone fills in a form.
class SectionInfo {
  const SectionInfo({this.status = 'on', this.canSee = true, this.canPost = true, this.hint, this.message, this.fee});

  factory SectionInfo.fromJson(Map<String, dynamic> j) => SectionInfo(
        status: j['status'] as String? ?? 'on',
        canSee: j['can_see'] as bool? ?? true,
        canPost: j['can_post'] as bool? ?? true,
        hint: j['hint'] as String?,
        message: j['message'] as String?,
        fee: (j['fee'] as num?)?.toInt(),
      );

  final String status; // on | soon | testers | off
  final bool canSee, canPost;
  final String? hint, message;

  /// Naira for one post, or null when posting costs nothing or isn't open.
  final int? fee;

  bool get mustPay => (fee ?? 0) > 0;
}

/// market, housing, roommates, events, services, food. A section that isn't in the map is open.
final sectionsProvider = FutureProvider<Map<String, SectionInfo>>((ref) async {
  ref.watch(authUserProvider.select((u) => u.value?.id));
  final campus = ref.watch(activeCampusProvider.select((c) => c.id));
  try {
    final rows = await Supabase.instance.client.rpc('my_sections', params: {'p_campus': campus}) as List;
    return {for (final r in rows.cast<Map<String, dynamic>>()) r['section'] as String: SectionInfo.fromJson(r)};
  } catch (_) {
    return const {}; // offline, or a server without sections yet: the database still decides
  }
});

SectionInfo sectionOf(WidgetRef ref, String section) => ref.watch(sectionsProvider).value?[section] ?? const SectionInfo();

/// Shows [child], or why this part isn't open to this person.
class SectionGate extends ConsumerWidget {
  const SectionGate(this.section, {super.key, this.posting = false, required this.child});

  final String section;
  final bool posting;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(sectionsProvider);
    if (posting && sections.isLoading && !sections.hasValue) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    final info = sections.value?[section] ?? const SectionInfo();
    if (posting ? info.canPost : info.canSee) return child;

    final verify = info.hint == 'need_hosts' || info.hint == 'need_verified';
    final name = section == 'market' ? 'The market' : '${section[0].toUpperCase()}${section.substring(1)}';
    final soon = info.status == 'soon' || info.status == 'testers';
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(verify ? Icons.verified_user_outlined : soon ? Icons.hourglass_top_rounded : Icons.lock_outline_rounded, size: 56),
            const SizedBox(height: 16),
            Text(verify ? 'Get verified first' : soon ? '$name is coming soon' : "$name isn't open to you yet",
                textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(posting && info.message != null ? info.message! : 'Please check back later.', textAlign: TextAlign.center),
            const SizedBox(height: 20),
            if (verify) FilledButton(onPressed: () => context.push('/verification'), child: const Text('Verify my account')),
            if (section == 'food' && !posting && info.canPost)
              FilledButton(onPressed: () => context.push('/my-kitchen'), child: const Text('Register your kitchen')),
            TextButton(onPressed: () => context.canPop() ? context.pop() : context.go('/home'), child: const Text('Go back')),
          ]),
        ),
      ),
    );
  }
}

/// The reason in our own rules' words, or a general one.
String postProblem(Object e) => e is PostgrestException && (e.code == 'P0001' || (e.hint ?? '').isNotEmpty)
    ? e.message
    : "That didn't save. Check your connection and try again.";

/// Pays for one post that is saved but not live. True once Paystack confirmed it.
Future<bool> payToPost(BuildContext context, {required String section, required String postId, required String title, required int fee}) async {
  final r = await PaystackCheckoutSheet.show(
    context,
    amount: fee,
    purpose: 'posting_fee',
    title: section == 'events' ? 'Post your event' : 'Post your service',
    subtitle: title,
    metadata: {'section': section, 'post_id': postId},
  );
  return r?.isSuccess ?? false;
}

/// What posting here costs, at the top of the form. Nothing when it's free.
class PostingFeeNote extends ConsumerWidget {
  const PostingFeeNote(this.section, {super.key});
  final String section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = sectionOf(ref, section);
    if (!info.mustPay) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: ListTile(
        leading: const Icon(Icons.payments_outlined),
        title: Text('Posting costs ${PlazaCurrency.format(info.fee)}'),
        subtitle: Text(section == 'events' ? 'Also for free events. You pay at the end, then it goes up.' : 'You pay at the end, then it goes up.'),
      ),
    );
  }
}

const _tables = {'events': ('campus_events', 'organizer_id'), 'services': ('campus_services', 'provider_id')};

/// The person's own posts that are saved but not paid for.
final unpaidPostsProvider = FutureProvider.autoDispose.family<List<({String id, String title})>, String>((ref, section) async {
  final me = ref.watch(authUserProvider.select((u) => u.value?.id));
  if (me == null) return const [];
  final (table, owner) = _tables[section]!;
  final rows = await Supabase.instance.client.from(table).select('id, title').eq(owner, me).eq('status', 'awaiting_payment').order('created_at');
  return [for (final r in rows) (id: r['id'] as String, title: r['title'] as String)];
});

/// "Not live yet: pay ₦X" cards. Shows nothing when everything is paid.
class UnpaidPosts extends ConsumerWidget {
  const UnpaidPosts(this.section, {super.key, this.onPaid});

  final String section;
  final VoidCallback? onPaid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(unpaidPostsProvider(section)).value ?? const [];
    final fee = sectionOf(ref, section).fee ?? 0;
    return Column(children: [
      for (final p in posts)
        Card(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text("Not live yet. It goes up when it's paid for."),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                if (fee > 0)
                  FilledButton(
                    onPressed: () async {
                      if (!await payToPost(context, section: section, postId: p.id, title: p.title, fee: fee)) return;
                      ref.invalidate(unpaidPostsProvider(section));
                      onPaid?.call();
                    },
                    child: Text('Pay ${PlazaCurrency.format(fee)}'),
                  ),
                TextButton(
                  onPressed: () async {
                    try {
                      await Supabase.instance.client.from(_tables[section]!.$1).delete().eq('id', p.id);
                      ref.invalidate(unpaidPostsProvider(section));
                    } catch (e) {
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(postProblem(e))));
                    }
                  },
                  child: const Text('Delete'),
                ),
              ]),
            ]),
          ),
        ),
    ]);
  }
}
