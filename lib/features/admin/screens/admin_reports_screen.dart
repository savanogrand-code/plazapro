import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_campus_provider.dart';
import '../providers/admin_provider.dart';

const _reasons = {
  'scam': 'Scam',
  'money': 'Asked for money before meeting',
  'fake': 'Fake or misleading',
  'gone': 'No longer available',
  'rude': 'Insults, threats or harassment',
  'banned': 'Illegal or dangerous',
  'wrong': 'Wrong or can\'t be read',
  'other': 'Something else',
};
const _kinds = {'housing': 'Lodge', 'market': 'Market', 'roommates': 'Roommate', 'events': 'Event', 'services': 'Service', 'food': 'Kitchen', 'study': 'Paper', 'user': 'Person'};
final _when = DateFormat('d MMM, HH:mm');

/// Where staff can see it. The share pages show the sections the web app doesn't have.
String? reportedLink(String kind, String id) => switch (kind) {
      'user' => 'https://app.plazapro.shop/people/$id',
      'roommates' => 'https://app.plazapro.shop/roommates/$id',
      'housing' || 'market' || 'events' || 'services' || 'food' || 'study' => 'https://go.plazapro.shop/$kind/$id',
      _ => null,
    };

/// What people reported, most reported first. A decision closes every report about the same post.
class AdminReportsScreen extends ConsumerWidget {
  const AdminReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final muted = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final isAdmin = const ['admin', 'super_admin'].contains(ref.watch(userProfileProvider).value?.role);
    final reports = ref.watch(pendingReportsProvider);
    void reload() => ref
      ..invalidate(pendingReportsProvider)
      ..invalidate(adminStatsProvider);

    Future<void> decide(Map<String, dynamic> r, String action) async {
      final messenger = ScaffoldMessenger.of(context);
      final reason = await showDialog<String>(context: context, builder: (_) => _DecideDialog(r, action));
      if (reason == null) return;
      try {
        await ref.read(adminRepositoryProvider).decideReport(r['kind'] as String, r['id'] as String, action, reason);
        messenger.showSnackBar(SnackBar(content: Text(switch (action) { 'nothing' => 'Report closed', 'take_down' => 'Taken down', _ => 'Account suspended' })));
      } catch (e) {
        messenger.showSnackBar(SnackBar(backgroundColor: CampusColors.error, content: Text(e is PostgrestException ? e.message : 'That didn\'t save. Check your connection and try again.')));
      }
      reload();
    }

    Widget card(Map<String, dynamic> r) {
      final kind = r['kind'] as String, person = kind == 'user', gone = r['gone'] == true;
      final said = List<Map<String, dynamic>>.from(r['said'] as List);
      final people = r['people'] as int, earlier = r['earlier'] as int? ?? 0, tickets = r['tickets'] as int? ?? 0;
      final link = gone ? null : reportedLink(kind, r['id'] as String);
      final down = const ['delisted', 'rejected', 'archived', 'suspended', 'waiting'].contains(r['state']);
      final canTakeDown = !person && !gone && !down && (kind != 'study' || isAdmin);
      final canSuspend = isAdmin && r['owner_name'] != null && r['owner_suspended'] != true && r['owner_staff'] != true;
      final name = r['title'] as String? ?? 'Unknown post';
      return CampusCard(
        padding: const EdgeInsets.all(CampusSpacing.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(name, style: CampusTextStyles.headingSM(color: text))),
            const SizedBox(width: 12),
            Text('$people ${people == 1 ? 'report' : 'reports'}', style: CampusTextStyles.labelMD(color: CampusColors.error)),
          ]),
          Text(
            [
              _kinds[kind] ?? 'Post',
              if (!person && r['owner_name'] != null) 'by ${r['owner_name']}${r['owner_verified'] == true ? ' (verified)' : ''}',
              if (ref.watch(adminCampusProvider) == null && r['campus_id'] != null) '${r['campus_id']}'.toUpperCase(),
            ].join(' · '),
            style: CampusTextStyles.bodySM(color: muted),
          ),
          for (final note in [
            if (gone) 'It has been deleted.',
            if (down && !person) 'It\'s already off Plaza.',
            if (r['owner_suspended'] == true) 'This account is suspended.',
            if (earlier > 0) 'We acted on $earlier earlier ${earlier == 1 ? 'report' : 'reports'} about this person.',
            if (tickets > 0) '$tickets paid ${tickets == 1 ? 'ticket' : 'tickets'} sold.',
          ])
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(note, style: CampusTextStyles.labelMD(color: CampusColors.error))),
          const SizedBox(height: 10),
          for (final s in said.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_reasons[s['reason']] ?? '${s['reason']}', style: CampusTextStyles.labelMD(color: text)),
                if (s['details'] != null) Text('${s['details']}', style: CampusTextStyles.bodyMD(color: text)),
                Text('${s['by']}, ${_when.format(DateTime.parse(s['at'] as String).toLocal())}', style: CampusTextStyles.bodySM(color: muted)),
              ]),
            ),
          if (said.length > 5) Text('and ${said.length - 5} more', style: CampusTextStyles.bodySM(color: muted)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (canTakeDown) FilledButton(onPressed: () => decide(r, 'take_down'), child: Text('Take down', semanticsLabel: 'Take down $name')),
            if (canSuspend) OutlinedButton(onPressed: () => decide(r, 'suspend'), child: Text('Suspend person', semanticsLabel: 'Suspend person, $name')),
            OutlinedButton(onPressed: () => decide(r, 'nothing'), child: Text(gone || down ? 'Close report' : 'Nothing wrong', semanticsLabel: 'Close report, $name')),
            if (link != null) TextButton(onPressed: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication), child: Text('Look at it', semanticsLabel: 'Look at $name')),
          ]),
        ]),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? CampusColors.backgroundDark : CampusColors.background,
      body: RefreshIndicator(
        color: CampusColors.amber,
        onRefresh: () async {
          reload();
          await ref.read(pendingReportsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.all(CampusSpacing.pagePadding),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text('Reports', style: CampusTextStyles.headingLG(color: text))),
                    IconButton(tooltip: 'Refresh', onPressed: reload, icon: Icon(Icons.refresh_rounded, color: muted)),
                  ]),
                  Text('Most reported first. The person is never told who reported them.', style: CampusTextStyles.bodyMD(color: muted)),
                  const SizedBox(height: CampusSpacing.lg),
                  ...reports.when(
                    loading: () => [const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator(color: CampusColors.amber)))],
                    error: (_, _) => [
                      Text('Reports didn\'t load.', style: CampusTextStyles.bodyMD(color: text)),
                      const SizedBox(height: 8),
                      Align(alignment: Alignment.centerLeft, child: OutlinedButton(onPressed: reload, child: const Text('Try again'))),
                    ],
                    data: (all) => all.isEmpty
                        ? [Padding(padding: const EdgeInsets.symmetric(vertical: 48), child: Text('No reports waiting.', textAlign: TextAlign.center, style: CampusTextStyles.headingSM(color: text)))]
                        : [for (final r in all) Padding(padding: const EdgeInsets.only(bottom: CampusSpacing.md), child: card(r))],
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DecideDialog extends StatefulWidget {
  const _DecideDialog(this.report, this.action);
  final Map<String, dynamic> report;
  final String action;
  @override
  State<_DecideDialog> createState() => _DecideDialogState();
}

class _DecideDialogState extends State<_DecideDialog> {
  final _reason = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report, nothing = widget.action == 'nothing', suspend = widget.action == 'suspend';
    final who = r['owner_name'] ?? r['title'], tickets = r['tickets'] as int? ?? 0;
    return AlertDialog(
      title: Text(nothing ? 'Close this report?' : suspend ? 'Suspend $who?' : 'Take down ${r['title']}?'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nothing
                ? 'Nothing changes on Plaza. The people who reported it are thanked.'
                : suspend
                    ? 'They can\'t post any more.${r['kind'] == 'user' ? '' : ' This post comes down too.'} Their other posts stay up until you take them down.'
                    : r['kind'] == 'study'
                        ? 'It goes back to the papers waiting to be checked.'
                        : 'Nobody will see it, and they can\'t put it back.'),
            if (!nothing && tickets > 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text('$tickets paid ${tickets == 1 ? 'ticket was' : 'tickets were'} sold. Refund the buyers in Paystack.', style: const TextStyle(color: CampusColors.error))),
            if (!nothing) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _reason,
                autofocus: true,
                maxLength: 300,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(labelText: 'Reason', helperText: 'They will see this. Don\'t say who reported it.', helperMaxLines: 2, errorText: _problem),
              ),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => !nothing && _reason.text.trim().isEmpty ? setState(() => _problem = 'Write a reason') : Navigator.pop(context, _reason.text.trim()),
          child: Text(nothing ? 'Close it' : suspend ? 'Suspend' : 'Take down'),
        ),
      ],
    );
  }
}
