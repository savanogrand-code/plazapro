import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_campus_provider.dart';
import '../providers/admin_prices_provider.dart';
import '../providers/admin_sections_provider.dart';
import '../widgets/prices_card.dart';

String _problem(Object e) => e is PostgrestException && (e.code == 'P0001' || e.code == '22023') ? e.message : "That didn't save. Try again.";

/// Which parts of Plaza are open, who can see and post in each, what posting costs, and the posts that wait for a check.
class AdminSectionsScreen extends ConsumerWidget {
  const AdminSectionsScreen({super.key});

  Future<void> _do(BuildContext context, Future<void> Function() work, String done, VoidCallback refresh) async {
    final say = ScaffoldMessenger.of(context);
    try {
      await work();
      say.showSnackBar(SnackBar(content: Text(done), backgroundColor: CampusColors.success));
    } catch (e) {
      say.showSnackBar(SnackBar(content: Text(_problem(e)), backgroundColor: CampusColors.error));
    }
    refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final muted = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final canManage = const ['admin', 'super_admin'].contains(ref.watch(userProfileProvider).value?.role);
    final campus = ref.watch(adminCampusProvider);
    final where = adminCampusLabel(ref, campus);

    List<Widget> load<T>(AsyncValue<T> v, String what, VoidCallback again, List<Widget> Function(T) show) => switch (v) {
          AsyncData(:final value) => show(value),
          AsyncError() => [
              Text("Couldn't load $what.", style: CampusTextStyles.bodyMD(color: CampusColors.error)),
              Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: again, child: const Text('Try again'))),
            ],
          _ => [const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))],
        };

    Widget heading(String title, String sub, {Widget? action}) => Padding(
          padding: const EdgeInsets.only(top: CampusSpacing.xl, bottom: CampusSpacing.sm),
          child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 8, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: CampusTextStyles.headingMD(color: text)),
              Text(sub, style: CampusTextStyles.bodySM(color: muted)),
            ]),
            ?action,
          ]),
        );

    void refreshWaiting() => ref.invalidate(waitingPostsProvider);
    void refreshPeople() => ref.invalidate(sectionPeopleProvider);

    return Scaffold(
      backgroundColor: isDark ? CampusColors.backgroundDark : CampusColors.background,
      body: ListView(padding: const EdgeInsets.all(CampusSpacing.pagePadding), children: [
        Text('Sections', style: CampusTextStyles.headingLG(color: text)),
        const SizedBox(height: 4),
        Text('$where: what is open, who can use it and what posting costs.', style: CampusTextStyles.bodySM(color: muted)),
        const SizedBox(height: CampusSpacing.lg),
        ...load(ref.watch(sectionRulesProvider), 'the sections', () => ref.invalidate(sectionRulesProvider), (rules) => [
              for (final r in rules)
                Padding(
                  padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
                  child: CampusCard(
                    padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.md),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            Text(sectionNames[r.section]!, style: CampusTextStyles.headingSM(color: text)),
                            Text(statusNames[r.status]!, style: CampusTextStyles.labelMD(color: r.status == 'on' ? CampusColors.success : muted)),
                          ]),
                          const SizedBox(height: 4),
                          Text('Seen by: ${seeNames[r.whoSee]}\nPosted by: ${r.section == 'food' ? 'kitchens you approve' : postNames[r.whoPost]}', style: CampusTextStyles.bodySM(color: text)),
                          if (r.section != 'food' && r.approval != 'none') Text('You check: ${approvalNames[r.approval]!.toLowerCase()}', style: CampusTextStyles.bodySM(color: text)),
                          if (r.dailyLimit != null) Text('At most ${r.dailyLimit} posts a day each', style: CampusTextStyles.bodySM(color: text)),
                          if (r.needsFee)
                            Text('No posting fee set, so nobody can post yet', style: CampusTextStyles.bodySM(color: CampusColors.error))
                          else if (r.fee != null)
                            Text(r.fee == 0 ? 'Posting is free' : '${PlazaCurrency.format(r.fee)} for each post', style: CampusTextStyles.bodySM(color: text)),
                          if (r.mixed) Text('Not the same on every campus', style: CampusTextStyles.bodySM(color: muted)),
                        ]),
                      ),
                      if (canManage)
                        OutlinedButton(
                          onPressed: () async {
                            final next = await showDialog<SectionRule>(context: context, builder: (_) => _RuleDialog(r, where: where));
                            if (next == null || !context.mounted) return;
                            await _do(context, () => saveSection(campus, next), '${sectionNames[r.section]} saved for $where.', () => ref.invalidate(sectionRulesProvider));
                          },
                          child: Text('Change', semanticsLabel: 'Change ${sectionNames[r.section]}'),
                        ),
                    ]),
                  ),
                ),
            ]),
        heading('Prices', 'What people pay to go to the top, and what Plaza keeps of ticket sales.'),
        ...load(ref.watch(pricesProvider), 'the prices', () => ref.invalidate(pricesProvider), (prices) => [
              if (prices != null)
                PricesCard(
                  prices,
                  where: where,
                  onSave: canManage ? (boosts, percent) => _do(context, () => savePrices(campus, boosts, percent), 'Prices saved for $where.', () => ref.invalidate(pricesProvider)) : null,
                ),
            ]),
        heading('Waiting for you', 'Kitchens, events that sell tickets, and anything you chose to check.'),
        ...load(ref.watch(waitingPostsProvider), 'the waiting list', refreshWaiting, (posts) => [
              if (posts.isEmpty) Text('Nothing is waiting.', style: CampusTextStyles.bodyMD(color: muted)),
              for (final p in posts)
                Padding(
                  padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
                  child: CampusCard(
                    padding: const EdgeInsets.all(CampusSpacing.md),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if ((p.photo ?? '').startsWith('https://'))
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: CachedNetworkImage(imageUrl: p.photo!, width: 72, height: 72, fit: BoxFit.cover, errorWidget: (_, _, _) => const SizedBox(width: 72, height: 72, child: Icon(Icons.image_not_supported_outlined))),
                            ),
                          ),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.title, style: CampusTextStyles.headingSM(color: text)),
                            Text(
                              [
                                sectionNames[p.section]!,
                                p.ownerId == null ? 'no owner' : '${p.ownerName ?? 'No name'}${p.ownerVerified ? ' (verified)' : ''}',
                                if (campus == null && p.campusId != null) p.campusId!.toUpperCase(),
                              ].join(' · '),
                              style: CampusTextStyles.bodySM(color: muted),
                            ),
                            if (p.feePaid != null) Text('Paid ${PlazaCurrency.format(p.feePaid)} to post', style: CampusTextStyles.bodySM(color: CampusColors.success)),
                            const SizedBox(height: 4),
                            Text(p.about, maxLines: 6, overflow: TextOverflow.ellipsis, style: CampusTextStyles.bodySM(color: text)),
                          ]),
                        ),
                      ]),
                      if (canManage)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Wrap(spacing: 8, children: [
                            TextButton(
                              onPressed: () async {
                                final why = await showDialog<String>(context: context, builder: (_) => _ReasonDialog(p));
                                if (why == null || !context.mounted) return;
                                await _do(context, () => reviewPost(p, approve: false, reason: why), "${p.title} wasn't approved.", refreshWaiting);
                              },
                              child: Text('Reject', semanticsLabel: 'Reject ${p.title}'),
                            ),
                            FilledButton(
                              onPressed: () => _do(context, () => reviewPost(p, approve: true), '${p.title} is live.', refreshWaiting),
                              child: Text('Approve', semanticsLabel: 'Approve ${p.title}'),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                ),
            ]),
        heading(
          'Allowed and blocked people',
          "Allowed people get in where it's for testers or chosen people. Blocked people can't post there. This counts on every campus.",
          action: canManage
              ? OutlinedButton.icon(
                  onPressed: () async {
                    final pick = await showDialog<({String id, String name, String section, String access})>(context: context, builder: (_) => const _PersonDialog());
                    if (pick == null || !context.mounted) return;
                    await _do(context, () => setSectionPerson(pick.id, pick.section, pick.access),
                        '${pick.name} is now ${pick.access == 'allow' ? 'allowed' : 'blocked'} in ${sectionNames[pick.section]}.', refreshPeople);
                  },
                  icon: const Icon(Icons.person_add_alt_rounded, size: 18),
                  label: const Text('Add a person'),
                )
              : null,
        ),
        ...load(ref.watch(sectionPeopleProvider), 'the people', refreshPeople, (people) => [
              if (people.isEmpty) Text('Nobody yet.', style: CampusTextStyles.bodyMD(color: muted)),
              for (final p in people)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.name),
                  subtitle: Text('${p.allowed ? 'Allowed' : 'Blocked'} in ${sectionNames[p.section]}'),
                  trailing: canManage
                      ? IconButton(
                          tooltip: 'Remove ${p.name}',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => _do(context, () => setSectionPerson(p.userId, p.section, null), '${p.name} follows the normal rules again.', refreshPeople),
                        )
                      : null,
                ),
            ]),
      ]),
    );
  }
}

Widget _pick(String label, Map<String, String> names, String value, ValueChanged<String> onChanged) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        items: [for (final e in names.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => onChanged(v!),
      ),
    );

class _RuleDialog extends StatefulWidget {
  const _RuleDialog(this.rule, {required this.where});
  final SectionRule rule;
  final String where;
  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  final _form = GlobalKey<FormState>();
  late var _status = widget.rule.status, _see = widget.rule.whoSee, _post = widget.rule.whoPost, _approval = widget.rule.approval;
  late final _limit = TextEditingController(text: '${widget.rule.dailyLimit ?? ''}');
  late final _fee = TextEditingController(text: '${widget.rule.fee ?? ''}');

  @override
  void dispose() {
    _limit.dispose();
    _fee.dispose();
    super.dispose();
  }

  Widget _number(TextEditingController c, String label, String help, int min, int max) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 5, border: const OutlineInputBorder()),
          validator: (v) {
            if ((v ?? '').isEmpty) return null;
            final n = int.tryParse(v!);
            return n == null || n < min || n > max ? 'Between $min and $max' : null;
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final r = widget.rule;
    final food = r.section == 'food';
    return AlertDialog(
      title: Text('${sectionNames[r.section]}, ${widget.where}'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 8),
              if (r.mixed) const Padding(padding: EdgeInsets.only(bottom: 14), child: Text('Campuses have different settings now. Saving gives all of them these.')),
              _pick('Status', statusNames, _status, (v) => setState(() => _status = v)),
              if (_status == 'off') const Padding(padding: EdgeInsets.only(bottom: 14), child: Text('Posts are hidden, not deleted. They come back when you turn it on.')),
              _pick('Who can see it', seeNames, _see, (v) => _see = v),
              _pick(food ? 'Who can register a kitchen' : 'Who can post', postNames, _post, (v) => _post = v),
              if (food)
                const Padding(padding: EdgeInsets.only(bottom: 14), child: Text('Every kitchen waits for your approval.'))
              else
                _pick('What you check before it goes live', approvalNames, _approval, (v) => _approval = v),
              _number(_limit, 'Posts a day for each person', 'Empty: no limit', 1, 100),
              if (paidSections.contains(r.section)) _number(_fee, 'Posting fee in naira', 'People pay this for each post, also for free events. 0: free. Empty: nobody can post.', 0, 1000000),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, SectionRule(section: r.section, status: _status, whoSee: _see, whoPost: _post, approval: _approval, dailyLimit: int.tryParse(_limit.text), fee: int.tryParse(_fee.text)));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog(this.post);
  final WaitingPost post;
  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _why = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Reject ${widget.post.title}?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.post.feePaid != null)
            Padding(padding: const EdgeInsets.only(bottom: 14), child: Text('They paid ${PlazaCurrency.format(widget.post.feePaid)}. If you want to give it back, refund it in Paystack.')),
          TextField(
            controller: _why,
            maxLines: 3,
            maxLength: 500,
            autofocus: true,
            decoration: InputDecoration(labelText: "What's wrong with it?", helperText: 'They will read this.', errorText: _error, border: const OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => _why.text.trim().isEmpty ? setState(() => _error = 'Say why, so they know what to change') : Navigator.pop(context, _why.text.trim()),
            child: const Text('Reject'),
          ),
        ],
      );
}

class _PersonDialog extends StatefulWidget {
  const _PersonDialog();
  @override
  State<_PersonDialog> createState() => _PersonDialogState();
}

class _PersonDialogState extends State<_PersonDialog> {
  final _name = TextEditingController();
  var _section = 'market', _access = 'allow';
  List<({String id, String name, String campus})>? _found;
  ({String id, String name, String campus})? _chosen;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_name.text.trim().length < 2) return setState(() => _error = 'Type at least two letters');
    try {
      final found = await findPeople(_name.text);
      if (mounted) setState(() => (_found = found, _chosen = null, _error = null));
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't search. Try again.");
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Allow or block a person'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 8),
              _pick('Section', sectionNames, _section, (v) => _section = v),
              _pick('What to do', const {'allow': 'Allow them in', 'block': 'Stop them posting'}, _access, (v) => _access = v),
              TextField(
                controller: _name,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: 'Their name',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(tooltip: 'Search', onPressed: _search, icon: const Icon(Icons.search_rounded)),
                ),
              ),
              if (_found?.isEmpty ?? false) const Padding(padding: EdgeInsets.only(top: 12), child: Text('Nobody found with that name.')),
              for (final p in _found ?? const <({String id, String name, String campus})>[])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(p == _chosen ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded),
                  title: Text(p.name),
                  subtitle: Text(p.campus),
                  onTap: () => setState(() => _chosen = p),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: _chosen == null ? null : () => Navigator.pop(context, (id: _chosen!.id, name: _chosen!.name, section: _section, access: _access)),
            child: const Text('Save'),
          ),
        ],
      );
}
