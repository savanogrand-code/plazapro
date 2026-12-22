import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/campus_model.dart';
import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_audit_provider.dart';
import '../providers/admin_campus_provider.dart';

/// Open and close campuses, add one, and see which ones people ask for.
class AdminCampusesScreen extends ConsumerWidget {
  const AdminCampusesScreen({super.key});

  void _say(BuildContext context, String text, {bool bad = false}) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text), backgroundColor: bad ? CampusColors.error : CampusColors.success));

  Future<void> _toggle(BuildContext context, WidgetRef ref, CampusModel c) async {
    final open = !c.isActive;
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(open ? 'Open ${c.shortName}?' : 'Close ${c.shortName}?'),
        content: Text(open
            ? 'People will be able to choose ${c.name} in the app, sign up to it and post there, starting now.'
            : 'People will no longer be able to choose ${c.name} or post there. Accounts and posts already there are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(open ? 'Open campus' : 'Close campus')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await setCampusOpen(c.id, open);
      ref.invalidate(adminCampusesProvider);
      await ref.read(adminAuditLogProvider.notifier).recordAction(
            adminName: ref.read(userProfileProvider).value?.fullName ?? 'Admin',
            action: open ? 'Opened campus' : 'Closed campus',
            target: c.name,
            category: 'Content',
          );
      if (context.mounted) _say(context, '${c.shortName} is now ${open ? 'open' : 'closed'}.');
    } catch (_) {
      if (context.mounted) _say(context, "Couldn't change ${c.shortName}. Only admins can open or close a campus.", bad: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final muted = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final canManage = const ['admin', 'super_admin'].contains(ref.watch(userProfileProvider).value?.role);
    final requests = ref.watch(campusRequestsProvider);

    return Scaffold(
      backgroundColor: isDark ? CampusColors.backgroundDark : CampusColors.background,
      body: ListView(
        padding: const EdgeInsets.all(CampusSpacing.pagePadding),
        children: [
          Row(children: [
            Expanded(child: Text('Campuses', style: CampusTextStyles.headingLG(color: text))),
            if (canManage)
              FilledButton.icon(
                onPressed: () async {
                  final name = await showDialog<String>(context: context, builder: (_) => const _AddCampusDialog());
                  if (name == null) return;
                  ref.invalidate(adminCampusesProvider);
                  if (context.mounted) _say(context, '$name added. It stays closed until you open it.');
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add campus'),
              ),
          ]),
          const SizedBox(height: 4),
          Text('Only open campuses can be chosen in the app.', style: CampusTextStyles.bodySM(color: muted)),
          const SizedBox(height: CampusSpacing.lg),
          ...ref.watch(adminCampusesProvider).when(
                loading: () => [const Center(child: CircularProgressIndicator())],
                error: (_, _) => [
                  Text("Couldn't load the campuses.", style: CampusTextStyles.bodyMD(color: CampusColors.error)),
                  TextButton(onPressed: () => ref.invalidate(adminCampusesProvider), child: const Text('Try again')),
                ],
                data: (campuses) => [
                  for (final c in campuses)
                    Padding(
                      padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
                      child: CampusCard(
                        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.md),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(c.name, style: CampusTextStyles.headingSM(color: text)),
                              const SizedBox(height: 2),
                              Text('${c.shortName} · ${c.city}, ${c.state}', style: CampusTextStyles.bodySM(color: muted)),
                              const SizedBox(height: 4),
                              Text(
                                switch (ref.watch(campusCountsProvider(c.id))) {
                                  AsyncData(:final value) => '${value.people} people · ${value.lodges} lodges · ${value.items} items',
                                  AsyncError() => "Couldn't count",
                                  _ => 'Counting…',
                                },
                                style: CampusTextStyles.bodySM(color: text),
                              ),
                            ]),
                          ),
                          Text(c.isActive ? 'Open' : 'Closed', style: CampusTextStyles.labelMD(color: c.isActive ? CampusColors.success : muted)),
                          const SizedBox(width: 8),
                          Semantics(
                            label: '${c.shortName} open',
                            child: Switch(
                              value: c.isActive,
                              onChanged: canManage ? (_) => _toggle(context, ref, c) : null,
                            ),
                          ),
                        ]),
                      ),
                    ),
                ],
              ),
          const SizedBox(height: CampusSpacing.xl),
          Text('Campuses people asked for', style: CampusTextStyles.headingMD(color: text)),
          const SizedBox(height: CampusSpacing.sm),
          ...switch (requests) {
            AsyncData(:final value) when value.isEmpty => [Text('No requests yet.', style: CampusTextStyles.bodyMD(color: muted))],
            AsyncData(:final value) => [
                for (final (name, n) in countRequests(value))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(child: Text(name, style: CampusTextStyles.bodyMD(color: text))),
                      Text(n == 1 ? '1 request' : '$n requests', style: CampusTextStyles.labelMD(color: muted)),
                    ]),
                  ),
              ],
            AsyncError() => [Text("Couldn't load the requests.", style: CampusTextStyles.bodyMD(color: CampusColors.error))],
            _ => [const Center(child: CircularProgressIndicator())],
          },
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

class _AddCampusDialog extends StatefulWidget {
  const _AddCampusDialog();
  @override
  State<_AddCampusDialog> createState() => _AddCampusDialogState();
}

class _AddCampusDialogState extends State<_AddCampusDialog> {
  final _form = GlobalKey<FormState>();
  final _c = List.generate(6, (_) => TextEditingController());
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => (_busy = true, _error = null));
    final v = [for (final c in _c) c.text.trim()];
    try {
      await addCampus(name: v[0], shortName: v[1], city: v[2], state: v[3], latitude: double.parse(v[4]), longitude: double.parse(v[5]));
      if (mounted) Navigator.pop(context, v[1]);
    } catch (e) {
      if (mounted) {
        setState(() => (_busy = false, _error = '$e'.contains('23505') ? 'A campus with that short name already exists.' : "That didn't save. Try again."));
      }
    }
  }

  Widget _field(int i, String label, {String? hint, double? limit}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _c[i],
          keyboardType: limit == null ? null : const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(labelText: label, hintText: hint),
          validator: (v) {
            final s = (v ?? '').trim();
            if (limit != null) {
              final n = double.tryParse(s);
              return n == null || n.abs() > limit ? 'Enter a number, like $hint' : null;
            }
            if (s.isEmpty) return 'Required';
            return i == 1 && campusIdFrom(s).isEmpty ? 'Use letters or numbers' : null;
          },
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add a campus'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(height: 6),
                _field(0, 'Full name', hint: 'University of Jos'),
                _field(1, 'Short name', hint: 'UNIJOS'),
                _field(2, 'City', hint: 'Jos'),
                _field(3, 'State', hint: 'Plateau State'),
                _field(4, 'Latitude', hint: '9.9489', limit: 90),
                _field(5, 'Longitude', hint: '8.8890', limit: 180),
                const Text('In Google Maps, right-click the main gate to copy both numbers. The map and distances use them.'),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: CampusColors.error))),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Add campus')),
        ],
      );
}
