import 'package:material_ui/material_ui.dart';

/// The Plaza "P" mark (gold on transparent).
class PlazaMark extends StatelessWidget {
  const PlazaMark({super.key, this.size = 32});
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/brand/logo_mark.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Plaza',
      );
}
