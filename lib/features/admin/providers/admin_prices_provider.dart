import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_campus_provider.dart';

typedef Boost = ({int days, int price});

/// What boosts cost and what Plaza keeps of each ticket. [mixed]: "All campuses" is chosen and they differ.
typedef Prices = ({List<Boost> boosts, double ticketPercent, bool mixed});

Prices? pricesFrom(List<Map<String, dynamic>> rows) {
  if (rows.isEmpty) return null;
  final r = rows.first;
  return (
    boosts: [for (final b in r['boosts'] as List) (days: (b['days'] as num).toInt(), price: (b['price'] as num).toInt())],
    ticketPercent: (r['ticket_percent'] as num).toDouble(),
    mixed: rows.map((x) => '${x['boosts']}|${x['ticket_percent']}').toSet().length > 1,
  );
}

final pricesProvider = FutureProvider.autoDispose<Prices?>((ref) async => pricesFrom(await Supabase.instance.client.from('prices').select().inCampus(ref.watch(adminCampusProvider)).order('campus_id', ascending: true)));

Future<void> savePrices(String? campusId, List<Boost> boosts, double ticketPercent) => Supabase.instance.client.rpc('set_prices', params: {
      'p_campus': campusId,
      'p_boosts': [for (final b in boosts) {'days': b.days, 'price': b.price}],
      'p_ticket_percent': ticketPercent,
    });

String percentText(double p) => '${p == p.roundToDouble() ? p.round() : p}%';

/// One event whose organizer is owed ticket money.
class PayoutDue {
  PayoutDue.fromJson(Map<String, dynamic> j)
      : eventId = j['event_id'] as String,
        title = j['title'] as String? ?? 'Event',
        campusId = j['campus_id'] as String?,
        date = DateTime.tryParse('${j['event_date']}')?.toLocal(),
        organizer = j['organizer'] as String? ?? 'No name',
        verified = j['verified'] == true,
        suspended = j['suspended'] == true,
        phone = j['phone'] as String?,
        tickets = _int(j['tickets']),
        cancelled = _int(j['cancelled']),
        gross = _int(j['gross']),
        percent = (j['percent'] as num?)?.toDouble() ?? 0,
        plazaShare = _int(j['plaza_share']),
        paidOut = _int(j['paid_out']),
        owed = _int(j['owed']),
        state = j['state'] as String? ?? '',
        bank = j['bank'] as String?,
        accountNumber = j['account_number'] as String?,
        accountName = j['account_name'] as String?,
        bankChanged = DateTime.tryParse('${j['bank_changed']}')?.toLocal();

  static int _int(dynamic v) => (v as num?)?.toInt() ?? 0;

  final String eventId, title, organizer, state;
  final String? campusId, phone, bank, accountNumber, accountName;
  final DateTime? date, bankChanged;
  final bool verified, suspended;
  final int tickets, cancelled, gross, plazaShare, paidOut, owed;
  final double percent;

  /// New details this close to a payout can mean someone else got into the account.
  bool newBank(DateTime now) => bankChanged != null && now.difference(bankChanged!).inDays < 3;

  /// The event is over for a day and there is an account to send to. One that was closed needs a look first.
  bool canPay(DateTime now) => owed > 0 && bank != null && (state == 'ready' || state == 'check') && (date == null || now.isAfter(date!.add(const Duration(hours: 24))));
}

typedef PayoutDone = ({String title, int amount, int tickets, String to, String reference, String by, DateTime at});

final payoutsProvider = FutureProvider.autoDispose<({List<PayoutDue> due, List<PayoutDone> done})>((ref) async {
  final j = await Supabase.instance.client.rpc('admin_payouts', params: {'p_campus': ref.watch(adminCampusProvider)}) as Map<String, dynamic>;
  return (
    due: [for (final e in j['events'] as List) PayoutDue.fromJson(e as Map<String, dynamic>)],
    done: [
      for (final d in j['done'] as List)
        (
          title: '${d['event_title']}',
          amount: (d['amount'] as num).toInt(),
          tickets: (d['tickets'] as num).toInt(),
          to: '${d['account_name']}, ${d['bank']}, ending ${d['ending']}',
          reference: '${d['bank_reference']}',
          by: '${d['paid_by_name'] ?? 'Admin'}',
          at: DateTime.parse('${d['paid_at']}').toLocal(),
        ),
    ],
  );
});

/// Records a transfer the admin already made. The amount and account they saw go along, so a late change is refused.
Future<void> markPaidOut(PayoutDue p, String bankReference) => Supabase.instance.client
    .rpc('mark_paid_out', params: {'p_event': p.eventId, 'p_amount': p.owed, 'p_number': p.accountNumber, 'p_bank_reference': bankReference});
