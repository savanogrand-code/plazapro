import 'package:intl/intl.dart';

/// Plaza Currency Formatter
/// Standardizes Nigerian Naira formatting (₦) across all feeds, cards, and details.
class PlazaCurrency {
  PlazaCurrency._();

  static final NumberFormat _standardFormatter = NumberFormat.currency(
    symbol: '₦',
    decimalDigits: 0,
  );

  static final NumberFormat _compactFormatter = NumberFormat.compact();

  /// Formats currency with standard thousands separators:
  /// - `PlazaCurrency.format(350000)` -> `"₦350,000"`
  /// - `PlazaCurrency.format(350000, period: 'yr')` -> `"₦350,000/yr"`
  /// - `PlazaCurrency.format(0, isFreeIfZero: true)` -> `"FREE"`
  static String format(
    num? amount, {
    String? period,
    bool compact = false,
    bool isFreeIfZero = false,
  }) {
    if (amount == null) return '₦0';
    if (amount <= 0 && isFreeIfZero) return 'FREE';

    final String base;
    if (compact) {
      base = '₦${_compactFormatter.format(amount)}';
    } else {
      base = _standardFormatter.format(amount);
    }

    if (period != null && period.isNotEmpty) {
      final cleanPeriod = period.startsWith('/') ? period.substring(1).trim() : period.trim();
      return '$base/$cleanPeriod';
    }
    return base;
  }

  /// Formats currency in compact notation:
  /// - `PlazaCurrency.compact(350000)` -> `"₦350K"`
  /// - `PlazaCurrency.compact(350000, period: 'yr')` -> `"₦350K/yr"`
  static String compact(num? amount, {String? period, bool isFreeIfZero = false}) {
    return format(
      amount,
      period: period,
      compact: true,
      isFreeIfZero: isFreeIfZero,
    );
  }
}
