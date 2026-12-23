import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';

/// Plaza's share of a ticket on one campus, in percent. Null when it can't be read.
final ticketShareProvider = FutureProvider.autoDispose.family<double?, String>((ref, campus) async {
  final r = await ref.watch(supabaseProvider).from('prices').select('ticket_percent').eq('campus_id', campus).maybeSingle();
  return (r?['ticket_percent'] as num?)?.toDouble();
});

String percentText(num p) => '${p == p.roundToDouble() ? p.round() : p}%';

/// What the organizer keeps, rounded the way the database does it.
int organizerShare(int price, num percent) => price - (price * percent / 100).round();

final eventMoneyProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
    (ref, event) async => Map<String, dynamic>.from(await ref.watch(supabaseProvider).rpc('my_event_money', params: {'p_event': event}) as Map));

final payoutAccountProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((ref) {
  final me = ref.watch(currentUserIdProvider);
  return me == null ? null : ref.watch(supabaseProvider).from('payout_accounts').select().eq('user_id', me).maybeSingle();
});

const banks = [
  'Access Bank', 'Ecobank', 'FCMB', 'Fidelity Bank', 'First Bank', 'Globus Bank', 'GTBank', 'Jaiz Bank', 'Keystone Bank', 'Kuda', 'Lotus Bank', 'Moniepoint', 'Opay', 'PalmPay', //
  'Polaris Bank', 'Providus Bank', 'Stanbic IBTC', 'Standard Chartered', 'Sterling Bank', 'TAJBank', 'UBA', 'Union Bank', 'Unity Bank', 'Wema Bank', 'Zenith Bank',
];
const _other = 'Another bank';

/// For the organizer: what was sold, what Plaza keeps, and when the rest arrives.
class EventMoneyCard extends ConsumerWidget {
  const EventMoneyCard(this.event, {super.key});
  final String event;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(eventMoneyProvider(event)).when(
        skipLoadingOnReload: true,
        loading: () => const Skeleton(height: 180, radius: 16),
        error: (_, _) => ErrorState(onRetry: () => ref.invalidate(eventMoneyProvider(event))),
        data: (m) {
          int n(String k) => (m[k] as num?)?.toInt() ?? 0;
          final account = ref.watch(payoutAccountProvider);
          final bank = account.value;
          final day = DateFormat('EEE d MMM').format(DateTime.parse('${m['pay_after']}').toLocal());
          final (note, tone) = switch (m['state']) {
            'paid' => ('All of it has been sent to you.', BadgeTone.verified),
            'check' => ('This event was closed. Our team will contact you about the money.', BadgeTone.neutral),
            'no_bank' => ('Add your bank details so we can pay you.', BadgeTone.accent),
            'ready' => ('Our team is sending your money.', BadgeTone.accent),
            _ => ('We send your money after the event, from $day.', BadgeTone.neutral),
          };
          Widget row(String what, String value, {bool big = false}) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(what, style: big ? context.text.titleMedium : context.text.bodyMedium)),
                  Text(value, style: big ? context.text.headlineSmall : context.text.bodyLarge),
                ]),
              );
          return Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                row('Tickets sold', naira(n('gross'))),
                row('Plaza keeps ${percentText(m['percent'] as num? ?? 0)}', '−${naira(n('plaza_share'))}'),
                const Divider(),
                row('You get', naira(n('your_share')), big: true),
                if (n('paid_out') > 0 && n('owed') > 0) row('Already sent', naira(n('paid_out'))),
                const SizedBox(height: 6),
                Text(note, style: context.text.bodyMedium?.copyWith(color: tone == BadgeTone.verified ? context.plaza.verified : tone == BadgeTone.accent ? context.plaza.accentText : context.plaza.muted)),
                const Divider(height: 24),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.account_balance_outlined),
                  title: Text(bank == null ? 'Bank details' : '${bank['bank']}, ending ${'${bank['account_number']}'.substring(6)}'),
                  subtitle: Text(account.hasError ? "Couldn't load them" : bank == null ? 'Not added yet' : '${bank['account_name']}'),
                  trailing: TextButton(
                    onPressed: account.isLoading
                        ? null
                        : account.hasError
                            ? () => ref.invalidate(payoutAccountProvider)
                            : () async {
                                final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => _BankSheet(bank));
                                if (saved != true || !context.mounted) return;
                                ref
                                  ..invalidate(payoutAccountProvider)
                                  ..invalidate(eventMoneyProvider(event));
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bank details saved')));
                              },
                    child: Text(account.hasError ? 'Try again' : bank == null ? 'Add' : 'Change'),
                  ),
                ),
              ]),
            ),
          );
        },
      );
}

class _BankSheet extends ConsumerStatefulWidget {
  const _BankSheet(this.old);
  final Map<String, dynamic>? old;
  @override
  ConsumerState<_BankSheet> createState() => _BankSheetState();
}

class _BankSheetState extends ConsumerState<_BankSheet> {
  final _form = GlobalKey<FormState>();
  late String? _bank = widget.old == null ? null : banks.contains(widget.old!['bank']) ? widget.old!['bank'] as String : _other;
  late final _otherBank = TextEditingController(text: _bank == _other ? '${widget.old!['bank']}' : '');
  late final _number = TextEditingController(text: '${widget.old?['account_number'] ?? ''}');
  late final _name = TextEditingController(text: '${widget.old?['account_name'] ?? ''}');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_otherBank, _number, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => (_busy = true, _error = null));
    try {
      await ref.read(supabaseProvider).rpc('set_payout_account', params: {'p_bank': _bank == _other ? _otherBank.text.trim() : _bank, 'p_number': _number.text, 'p_name': _name.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => (_busy = false, _error = e is PostgrestException && e.code == 'P0001' ? e.message : "Couldn't save. Check your connection and try again."));
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Where should we send your money?', style: context.text.headlineSmall),
              const SizedBox(height: 4),
              Text('Only you and the Plaza team who pay you see this. We never ask for your card, PIN or password.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
              const SizedBox(height: 18),
              DropdownButtonFormField<String>(
                initialValue: _bank,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Bank'),
                items: [for (final b in [...banks, _other]) DropdownMenuItem(value: b, child: Text(b))],
                onChanged: _busy ? null : (v) => setState(() => _bank = v),
                validator: (v) => v == null ? 'Choose your bank' : null,
              ),
              if (_bank == _other) ...[
                const SizedBox(height: 14),
                TextFormField(controller: _otherBank, maxLength: 60, decoration: const InputDecoration(labelText: 'Name of the bank', counterText: ''), validator: (v) => (v ?? '').trim().length < 2 ? 'Type the name of your bank' : null),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _number,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                decoration: const InputDecoration(labelText: 'Account number'),
                validator: (v) => (v ?? '').length != 10 ? 'An account number has 10 digits' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _name,
                maxLength: 100,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name on the account', counterText: ''),
                validator: (v) => (v ?? '').trim().length < 3 ? 'Type the name exactly as your bank has it' : null,
              ),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: context.text.bodyMedium?.copyWith(color: context.colors.error))),
              const SizedBox(height: 18),
              FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save')),
            ]),
          ),
        ),
      );
}
