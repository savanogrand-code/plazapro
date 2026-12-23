import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/widgets/campus_card.dart';
import '../providers/admin_prices_provider.dart';

String _days(int n) => n == 1 ? '1 day' : '$n days';

/// What boosts cost and what Plaza keeps of tickets, with a button to change them.
class PricesCard extends StatelessWidget {
  const PricesCard(this.prices, {super.key, required this.where, this.onSave});
  final Prices prices;
  final String where;

  /// Null for people who can only look.
  final Future<void> Function(List<Boost> boosts, double ticketPercent)? onSave;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final muted = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    return CampusCard(
      padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.md),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Boosts', style: CampusTextStyles.headingSM(color: text)),
            const SizedBox(height: 4),
            Text(
              prices.boosts.isEmpty ? 'Not on sale' : [for (final b in prices.boosts) '${_days(b.days)}: ${PlazaCurrency.format(b.price)}'].join('\n'),
              style: CampusTextStyles.bodySM(color: text),
            ),
            const SizedBox(height: 12),
            Text('Event tickets', style: CampusTextStyles.headingSM(color: text)),
            const SizedBox(height: 4),
            Text('Plaza keeps ${percentText(prices.ticketPercent)} of each ticket', style: CampusTextStyles.bodySM(color: text)),
            if (prices.mixed) Text('Not the same on every campus', style: CampusTextStyles.bodySM(color: muted)),
          ]),
        ),
        if (onSave != null)
          OutlinedButton(
            onPressed: () async {
              final next = await showDialog<({List<Boost> boosts, double percent})>(context: context, builder: (_) => _PricesDialog(prices, where));
              if (next != null) await onSave!(next.boosts, next.percent);
            },
            child: const Text('Change', semanticsLabel: 'Change prices'),
          ),
      ]),
    );
  }
}

class _PricesDialog extends StatefulWidget {
  const _PricesDialog(this.prices, this.where);
  final Prices prices;
  final String where;
  @override
  State<_PricesDialog> createState() => _PricesDialogState();
}

class _PricesDialogState extends State<_PricesDialog> {
  final _form = GlobalKey<FormState>();
  late final _rows = [for (final b in widget.prices.boosts) _Row(b.days, b.price)];
  final _gone = <_Row>[]; // a removed field may still be on screen for a moment
  late final _percent = TextEditingController(text: percentText(widget.prices.ticketPercent).replaceAll('%', ''));

  @override
  void dispose() {
    for (final r in [..._rows, ..._gone]) {
      r.days.dispose();
      r.price.dispose();
    }
    _percent.dispose();
    super.dispose();
  }

  String? _between(String? v, int min, int max) {
    final n = int.tryParse(v ?? '');
    return n == null || n < min || n > max ? '$min to $max' : null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Prices, ${widget.where}'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (widget.prices.mixed) const Padding(padding: EdgeInsets.only(bottom: 14), child: Text('Campuses have different prices now. Saving gives all of them these.')),
                const Text('Boosts, for any kind of post'),
                const SizedBox(height: 14),
                for (final r in _rows)
                  Padding(
                    key: ObjectKey(r),
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                        width: 84,
                        child: TextFormField(
                          controller: r.days,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(labelText: 'Days', border: OutlineInputBorder()),
                          validator: (v) => _between(v, 1, 90) ?? (_rows.where((x) => int.tryParse(x.days.text) == int.tryParse(v!)).length > 1 ? 'Twice' : null),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: r.price,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(labelText: 'Price', prefixText: '₦ ', border: OutlineInputBorder()),
                          validator: (v) => _between(v, 100, 1000000),
                        ),
                      ),
                      IconButton(tooltip: 'Remove this boost', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _gone.add(_rows.removeAt(_rows.indexOf(r))))),
                    ]),
                  ),
                if (_rows.isEmpty) const Padding(padding: EdgeInsets.only(bottom: 14), child: Text('With no prices, nobody can buy a boost.')),
                if (_rows.length < 6) TextButton.icon(onPressed: () => setState(() => _rows.add(_Row(null, null))), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add a boost')),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _percent,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
                  decoration: const InputDecoration(
                    labelText: "Plaza's share of each ticket",
                    suffixText: '%',
                    helperText: 'Counts for events posted from now on. Events that are already up keep their share.',
                    helperMaxLines: 3,
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    return n == null || n < 0 || n > 50 ? '0 to 50' : (n * 10 - (n * 10).round()).abs() > 1e-6 ? 'At most one digit after the point' : null;
                  },
                ),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              Navigator.pop(context, (boosts: [for (final r in _rows) (days: int.parse(r.days.text), price: int.parse(r.price.text))], percent: double.parse(_percent.text)));
            },
            child: const Text('Save'),
          ),
        ],
      );
}

class _Row {
  _Row(int? d, int? p)
      : days = TextEditingController(text: '${d ?? ''}'),
        price = TextEditingController(text: '${p ?? ''}');
  final TextEditingController days, price;
}
