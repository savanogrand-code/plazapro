import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_campus_provider.dart';
import '../providers/admin_prices_provider.dart';

final _day = DateFormat('d MMM y');

/// Which organizers are owed ticket money. Plaza sends nothing by itself: the admin makes the bank transfer, then records it here.
class AdminPayoutsScreen extends ConsumerWidget {
  const AdminPayoutsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final muted = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final canManage = const ['admin', 'super_admin'].contains(ref.watch(userProfileProvider).value?.role);
    final campus = ref.watch(adminCampusProvider);
    final now = DateTime.now();

    Widget heading(String title, String sub) => Padding(
          padding: const EdgeInsets.only(top: CampusSpacing.xl, bottom: CampusSpacing.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: CampusTextStyles.headingMD(color: text)),
            Text(sub, style: CampusTextStyles.bodySM(color: muted)),
          ]),
        );

    Widget due(PayoutDue p) {
      final (label, color) = switch (p.state) {
        'ready' => ('Ready to pay', CampusColors.success),
        'check' => ('Event was closed. Did it take place? If not, refund the buyers in Paystack instead.', CampusColors.error),
        'no_bank' => ('Waiting for their bank details', CampusColors.error),
        'waiting' => (p.date == null ? 'Not over yet' : 'Can be paid from ${_day.format(p.date!.add(const Duration(hours: 24)))}', muted),
        _ => ('Nothing left to pay', muted),
      };
      return Padding(
        padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
        child: CampusCard(
          padding: const EdgeInsets.all(CampusSpacing.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(p.title, style: CampusTextStyles.headingSM(color: text))),
              const SizedBox(width: 12),
              Text(PlazaCurrency.format(p.owed), style: CampusTextStyles.headingMD(color: text)),
            ]),
            Text(
              [
                '${p.organizer}${p.verified ? ' (verified)' : ''}',
                if (p.date != null) _day.format(p.date!),
                if (campus == null && p.campusId != null) p.campusId!.toUpperCase(),
                ?p.phone,
              ].join(' · '),
              style: CampusTextStyles.bodySM(color: muted),
            ),
            const SizedBox(height: 6),
            Text(
              '${p.tickets} ${p.tickets == 1 ? 'ticket' : 'tickets'}, ${PlazaCurrency.format(p.gross)}. Plaza keeps ${PlazaCurrency.format(p.plazaShare)} (${percentText(p.percent)}).'
              '${p.paidOut > 0 ? ' Already sent ${PlazaCurrency.format(p.paidOut)}.' : ''}',
              style: CampusTextStyles.bodySM(color: text),
            ),
            if (p.cancelled > 0) Text('${p.cancelled} cancelled, not counted. Refund them in Paystack if you haven\'t.', style: CampusTextStyles.bodySM(color: CampusColors.error)),
            if (p.bank != null) Text('${p.accountName}, ${p.bank}, ${p.accountNumber}', style: CampusTextStyles.bodySM(color: text)),
            if (p.suspended) Text('This account is suspended.', style: CampusTextStyles.bodySM(color: CampusColors.error)),
            const SizedBox(height: 4),
            Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
              Text(label, style: CampusTextStyles.labelMD(color: color)),
              if (canManage && p.canPay(now))
                FilledButton(
                  onPressed: () async {
                    final sent = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => _PayDialog(p));
                    ref.invalidate(payoutsProvider);
                    if (sent == true && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Recorded. ${p.organizer} has been told.'), backgroundColor: CampusColors.success));
                    }
                  },
                  child: Text('Pay out', semanticsLabel: 'Pay out ${p.title}'),
                ),
            ]),
          ]),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? CampusColors.backgroundDark : CampusColors.background,
      body: ListView(padding: const EdgeInsets.all(CampusSpacing.pagePadding), children: [
        Row(children: [
          Expanded(child: Text('Payouts', style: CampusTextStyles.headingLG(color: text))),
          IconButton(tooltip: 'Reload', onPressed: () => ref.invalidate(payoutsProvider), icon: const Icon(Icons.refresh_rounded)),
        ]),
        const SizedBox(height: 4),
        Text('${adminCampusLabel(ref, campus)}: ticket money that belongs to organizers.', style: CampusTextStyles.bodySM(color: muted)),
        ...switch (ref.watch(payoutsProvider)) {
          AsyncData(:final value) => [
              heading('To pay', 'A day after the event, send the money from your bank, then record it here.'),
              if (value.due.isEmpty) Text('Nobody is owed anything.', style: CampusTextStyles.bodyMD(color: muted)),
              for (final p in value.due) due(p),
              heading('Paid', 'The last 50.'),
              if (value.done.isEmpty) Text('Nothing yet.', style: CampusTextStyles.bodyMD(color: muted)),
              for (final d in value.done)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${PlazaCurrency.format(d.amount)} for ${d.title}'),
                  subtitle: Text('${d.to}\n${_day.format(d.at)} by ${d.by} · ${d.reference}'),
                  isThreeLine: true,
                ),
            ],
          AsyncError() => [
              const SizedBox(height: 24),
              Text("Couldn't load the payouts.", style: CampusTextStyles.bodyMD(color: CampusColors.error)),
              Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => ref.invalidate(payoutsProvider), child: const Text('Try again'))),
            ],
          _ => [const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))],
        },
      ]),
    );
  }
}

class _PayDialog extends StatefulWidget {
  const _PayDialog(this.p);
  final PayoutDue p;
  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  final _reference = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_reference.text.trim().length < 4) return setState(() => _error = 'Type the reference from your bank');
    setState(() => (_busy = true, _error = null));
    try {
      await markPaidOut(widget.p, _reference.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => (_busy = false, _error = e is PostgrestException && e.code == 'P0001' ? e.message : "That didn't save. Check your connection and try again."));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    Widget line(String what, String value, {bool copy = false}) => ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(what),
          subtitle: SelectableText(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          trailing: copy ? IconButton(tooltip: 'Copy ${what.toLowerCase()}', icon: const Icon(Icons.copy_rounded, size: 18), onPressed: () => Clipboard.setData(ClipboardData(text: value.replaceAll(RegExp(r'[₦,]'), '')))) : null,
        );
    return AlertDialog(
      title: Text('Pay ${p.organizer}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Send this from your bank first. Plaza only keeps the record.'),
            if (p.state == 'check') const Padding(padding: EdgeInsets.only(top: 10), child: Text('This event was closed. Only pay if it took place.', style: TextStyle(color: CampusColors.error))),
            if (p.newBank(DateTime.now()))
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('These bank details are less than 3 days old. Call the organizer before you pay.', style: TextStyle(color: CampusColors.error)),
              ),
            line('Amount', PlazaCurrency.format(p.owed), copy: true),
            line('Bank', p.bank!),
            line('Account number', p.accountNumber!, copy: true),
            line('Name on the account', p.accountName!),
            const SizedBox(height: 8),
            TextField(
              controller: _reference,
              enabled: !_busy,
              maxLength: 100,
              decoration: InputDecoration(labelText: 'Reference of your transfer', errorText: _error, errorMaxLines: 3, border: const OutlineInputBorder()),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Not yet')),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'I sent the money')),
      ],
    );
  }
}
