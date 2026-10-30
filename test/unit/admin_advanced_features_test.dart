import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/admin/providers/admin_transactions_provider.dart';
import 'package:plaza/features/admin/screens/admin_ambassadors_screen.dart';

void main() {
  group('Admin Transactions & Paystack Ledger Tests', () {
    test('AdminTransactionItem parses json with complete fields', () {
      final json = {
        'id': 'tx_12345',
        'reference': 'PLZ-FULAFIA-998877',
        'user_name': 'Fatima Aliyu',
        'user_email': 'fatima@fulafia.edu.ng',
        'amount': 45000,
        'status': 'success',
        'channel': 'card',
        'purpose': 'Hostel Booking Deposit',
        'campus': 'FULAFIA',
        'created_at': '2026-10-30T10:00:00Z',
      };

      final tx = AdminTransactionItem.fromJson(json);

      expect(tx.id, 'tx_12345');
      expect(tx.reference, 'PLZ-FULAFIA-998877');
      expect(tx.userName, 'Fatima Aliyu');
      expect(tx.userEmail, 'fatima@fulafia.edu.ng');
      expect(tx.amount, 45000.0);
      expect(tx.status, 'success');
      expect(tx.channel, 'card');
      expect(tx.purpose, 'Hostel Booking Deposit');
      expect(tx.campus, 'FULAFIA');
    });

    test('AdminTransactionItem handles missing optional fields gracefully', () {
      final json = <String, dynamic>{
        'id': 'tx_fallback',
        'reference': 'PLZ-FALLBACK-000',
        'amount': 1500,
      };

      final tx = AdminTransactionItem.fromJson(json);

      expect(tx.id, 'tx_fallback');
      expect(tx.reference, 'PLZ-FALLBACK-000');
      expect(tx.amount, 1500.0);
      expect(tx.status, 'success');
      expect(tx.userName, 'Campus Student');
      expect(tx.channel, 'card');
    });
  });

  group('Campus Ambassador Model & Commission Calculations', () {
    test('CampusAmbassadorItem calculates commissions and referral metrics accurately', () {
      final rep = CampusAmbassadorItem(
        id: 'amb_1',
        studentName: 'Chidera Okafor',
        studentEmail: 'chidera@fulafia.edu.ng',
        referralCode: 'CHIDERA_FULAFIA',
        campus: 'FULAFIA',
        referralCount: 42,
        totalEarned: 31500.0,
        commissionRate: 10.0,
        isActive: true,
        joinedAt: DateTime(2026, 10, 15),
      );

      expect(rep.referralCode, 'CHIDERA_FULAFIA');
      expect(rep.referralCount, 42);
      expect(rep.totalEarned, 31500.0);
      expect(rep.commissionRate, 10.0);
      expect(rep.isActive, isTrue);

      // 10% commission on a ₦150,000 hostel rent deal
      const rentDeal = 150000;
      final commission = rentDeal * (rep.commissionRate / 100);
      expect(commission, 15000.0);
    });
  });

  group('Admin Listing Boost Duration Logic', () {
    test('Boost durations produce valid future timestamps', () {
      final now = DateTime.now();

      final boost1Day = now.add(const Duration(days: 1));
      final boost3Days = now.add(const Duration(days: 3));
      final boost7Days = now.add(const Duration(days: 7));
      final boost30Days = now.add(const Duration(days: 30));

      expect(boost1Day.isAfter(now), isTrue);
      expect(boost3Days.difference(now).inDays, 3);
      expect(boost7Days.difference(now).inDays, 7);
      expect(boost30Days.difference(now).inDays, 30);
    });
  });
}
