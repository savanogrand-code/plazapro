import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/data/repositories/payment_repository.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';

/// Opens Paystack's hosted checkout and confirms the payment with the
/// server when the user comes back to the app (or taps "I've paid").
/// Returns the verified result, or null if the user gave up.
Future<PaymentResult?> showCheckout(
  BuildContext context, {
  required String title,
  required String subtitle,
  required int amount,
  required String purpose,
  required Map<String, dynamic> metadata,
}) {
  return showModalBottomSheet<PaymentResult>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => _CheckoutSheet(title: title, subtitle: subtitle, amount: amount, purpose: purpose, metadata: metadata),
  );
}

enum _Stage { review, starting, waiting, checking, done }

class _CheckoutSheet extends ConsumerStatefulWidget {
  const _CheckoutSheet({required this.title, required this.subtitle, required this.amount, required this.purpose, required this.metadata});
  final String title, subtitle, purpose;
  final int amount;
  final Map<String, dynamic> metadata;
  @override
  ConsumerState<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends ConsumerState<_CheckoutSheet> with WidgetsBindingObserver {
  _Stage _stage = _Stage.review;
  CheckoutSession? _session;
  String? _error;
  PaymentResult? _result;
  Timer? _poll;
  int _polls = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _stage == _Stage.waiting) _check(silent: true);
  }

  Future<void> _start() async {
    setState(() => (_stage = _Stage.starting, _error = null));
    try {
      final s = await ref.read(paymentRepoProvider).start(purpose: widget.purpose, metadata: widget.metadata);
      _session = s;
      final opened = await launchUrl(Uri.parse(s.url), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
      if (!opened) throw Exception('Could not open Paystack');
      setState(() => _stage = _Stage.waiting);
      // Background check every 6s for ~3 min, for users who stay on web tabs.
      _poll = Timer.periodic(const Duration(seconds: 6), (_) {
        if (++_polls > 30 || _stage != _Stage.waiting) return _poll?.cancel();
        _check(silent: true);
      });
    } catch (e) {
      setState(() => (_stage = _Stage.review, _error = e.toString().replaceFirst('Exception: ', '')));
    }
  }

  Future<void> _check({bool silent = false}) async {
    final s = _session;
    if (s == null || _stage == _Stage.checking || _stage == _Stage.done) return;
    setState(() => _stage = _Stage.checking);
    final r = await ref.read(paymentRepoProvider).verify(s.reference);
    if (!mounted) return;
    if (r.ok) {
      _poll?.cancel();
      setState(() => (_stage = _Stage.done, _result = r));
    } else {
      setState(() {
        _stage = _Stage.waiting;
        if (!silent) {
          _error = r.status == 'abandoned' || r.status == 'failed'
              ? 'Payment ${r.status}. You can try again. You were not charged for an incomplete payment.'
              : 'We haven\'t received confirmation yet. If you\'ve paid, wait a few seconds and check again.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: AnimatedSize(
          duration: PMotion.base,
          child: _stage == _Stage.done ? _success(context) : _body(context),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.title, style: context.text.headlineSmall),
        const SizedBox(height: 4),
        Text(widget.subtitle, style: context.text.bodySmall),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: context.plaza.sunken, borderRadius: PRadius.all(PRadius.md)),
          child: Row(children: [
            Text('Total', style: context.text.titleMedium),
            const Spacer(),
            Text(naira(widget.amount), style: context.text.headlineMedium),
          ]),
        ),
        const SizedBox(height: 16),
        if (_stage == _Stage.waiting || _stage == _Stage.checking)
          Row(children: [
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2)),
            const SizedBox(width: 12),
            Expanded(child: Text('Complete the payment in the Paystack page, then come back here.', style: context.text.bodyMedium)),
          ])
        else
          Row(children: [
            Icon(Icons.lock_outline_rounded, size: 16, color: context.plaza.muted),
            const SizedBox(width: 6),
            Expanded(child: Text('Card, bank transfer or USSD, secured by Paystack. Plaza never sees your card details.', style: context.text.bodySmall)),
          ]),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: context.text.bodyMedium?.copyWith(color: context.colors.error)),
        ],
        const SizedBox(height: 20),
        if (_stage == _Stage.waiting || _stage == _Stage.checking) ...[
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _stage == _Stage.checking ? null : () => _check(),
              child: Text(_stage == _Stage.checking ? 'Checking…' : 'I\'ve paid, confirm'),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextButton(onPressed: () => launchUrl(Uri.parse(_session!.url), webOnlyWindowName: '_blank'), child: const Text('Reopen Paystack'))),
            Expanded(child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))),
          ]),
        ] else ...[
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _stage == _Stage.starting ? null : _start,
              child: Text(_stage == _Stage.starting ? 'Opening Paystack…' : 'Pay ${naira(widget.amount)}'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Not now'))),
        ],
      ]);

  Widget _success(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 8),
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(color: context.plaza.verifiedSoft, shape: BoxShape.circle),
          child: Icon(Icons.check_rounded, size: 44, color: context.plaza.verified),
        ),
        const SizedBox(height: 16),
        Text('Payment confirmed', style: context.text.headlineMedium),
        const SizedBox(height: 6),
        Text('${naira(widget.amount)} · ${widget.title}', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context, _result), child: const Text('Continue'))),
        const SizedBox(height: 4),
        const Tag('Receipt sent to your email', icon: Icons.mail_outline_rounded),
      ]);
}

/// Listing boost tiers. Must match BOOST_TIERS in paystack-checkout.
const boostTiers = [(days: 3, price: 500), (days: 7, price: 1000), (days: 14, price: 1800)];

Future<bool> showBoostSheet(BuildContext context, {required String listingId, required String listingType, required String title}) async {
  final pick = await showModalBottomSheet<({int days, int price})>(
    context: context,
    builder: (c) {
      var sel = boostTiers[1];
      return StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Boost this listing', style: c.text.headlineSmall),
              const SizedBox(height: 4),
              Text('Featured listings show first in search and on Home, with an amber badge.', style: c.text.bodySmall),
              const SizedBox(height: 16),
              for (final t in boostTiers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: PRadius.all(PRadius.md),
                    onTap: () => set(() => sel = t),
                    child: AnimatedContainer(
                      duration: PMotion.fast,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: sel == t ? c.plaza.accentSoft : c.colors.surface,
                        borderRadius: PRadius.all(PRadius.md),
                        border: Border.all(color: sel == t ? c.colors.primary : c.plaza.line, width: sel == t ? 1.6 : 1),
                      ),
                      child: Row(children: [
                        Icon(sel == t ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: sel == t ? c.colors.primary : c.plaza.muted),
                        const SizedBox(width: 12),
                        Expanded(child: Text('${t.days} days', style: c.text.titleMedium)),
                        if (t.days == 7) ...[const Tag('Popular', tone: BadgeTone.accent), const SizedBox(width: 8)],
                        Text(naira(t.price), style: c.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(c, sel), child: const Text('Continue'))),
            ]),
          ),
        ),
      );
    },
  );
  if (pick == null || !context.mounted) return false;
  final r = await showCheckout(
    context,
    title: 'Boost · ${pick.days} days',
    subtitle: title,
    amount: pick.price,
    purpose: 'listing_bump',
    metadata: {'listing_id': listingId, 'listing_type': listingType, 'bump_days': pick.days},
  );
  return r?.ok ?? false;
}
