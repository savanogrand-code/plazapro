import 'package:material_ui/material_ui.dart';
import '../../core/theme/fonts.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/motion/motion.dart';
export '../../core/motion/motion.dart' show motion;

/// Each kind of post has its own colour, used from the Create menu through to its form.
enum PostKind {
  item(Color(0xFFFFC53D), Color(0xFF7A4A00)),
  place(Color(0xFF86D9A9), Color(0xFF17603C)),
  roommate(Color(0xFFFFA48F), Color(0xFF9C3420)),
  event(Color(0xFFBDAEFF), Color(0xFF4B3A9E)),
  service(Color(0xFF93CFF5), Color(0xFF17507A)),
  food(Color(0xFFFFA45C), Color(0xFF8C3A00)),
  paper(Color(0xFFD6DF6B), Color(0xFF545A00)),
  wanted(Color(0xFFFF9EC7), Color(0xFF8E1B52)),
  moving(Color(0xFF7FD8D2), Color(0xFF0F5550)),
  drop(Color(0xFFE5A3FF), Color(0xFF6A1C86));

  const PostKind(this.pop, this.deep);

  /// A bright block that carries dark text, and a deep shade that carries white text.
  final Color pop, deep;
}

/// The hand-painted sign lettering. For signs and big titles only.
TextStyle signFont(double size, {Color color = PColors.ink, double height = 1.1}) =>
    TextStyle(fontFamily: rowdies, fontWeight: FontWeight.w700, fontSize: size, height: height, color: color);

ThemeData postTheme(ThemeData t, PostKind k) {
  final dark = t.brightness == Brightness.dark;
  final p = t.extension<PlazaColors>()!;
  final main = dark ? k.pop : k.deep;
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(borderRadius: PRadius.all(14), borderSide: BorderSide(color: c, width: w));
  return t.copyWith(
    colorScheme: t.colorScheme.copyWith(primary: main, onPrimary: dark ? PColors.ink : Colors.white, secondary: main),
    extensions: [
      PlazaColors(
        muted: p.muted, line: p.line, sunken: p.sunken, verified: p.verified, verifiedSoft: p.verifiedSoft, //
        accentText: main, accentSoft: Color.alphaBlend(k.pop.withValues(alpha: dark ? .16 : .24), t.colorScheme.surface),
      ),
    ],
    inputDecorationTheme: t.inputDecorationTheme.copyWith(
      fillColor: t.colorScheme.surface,
      border: border(p.line, 1.5),
      enabledBorder: border(p.line, 1.5),
      focusedBorder: border(main, 2),
      errorBorder: border(t.colorScheme.error, 1.5),
      focusedErrorBorder: border(t.colorScheme.error, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 56), shape: RoundedRectangleBorder(borderRadius: PRadius.all(16)), textStyle: t.textTheme.titleLarge),
    ),
  );
}

/// The frame around every form. Phones: the sign on a colour band, then the form.
/// Wide screens: the sign stays in view on the left while the form scrolls on the right.
class PostScaffold extends StatelessWidget {
  const PostScaffold({super.key, required this.kind, required this.title, required this.sign, required this.form, required this.bar, required this.onClose, this.scroll});
  final PostKind kind;
  final String title;
  final Widget sign, form, bar;
  final VoidCallback onClose;
  final ScrollController? scroll;

  Widget get _bar => Align(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: bar));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 860;
    final close = IconButton(tooltip: 'Close', onPressed: onClose, icon: const Icon(Icons.close_rounded, color: PColors.ink));
    final heading = Semantics(header: true, child: Text(title, style: signFont(wide ? 38 : 27)));
    return Theme(
      data: postTheme(Theme.of(context), kind),
      child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  flex: 5,
                  child: Material(
                    color: kind.pop,
                    child: SafeArea(
                      right: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 16, 28, 28),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Transform.translate(offset: const Offset(-12, 0), child: close),
                          const SizedBox(height: 8),
                          heading,
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: SizedBox(width: double.infinity, child: FittedBox(child: Padding(padding: const EdgeInsets.all(10), child: sign)))),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 7,
                  // Its own Scaffold, so messages appear above the button instead of over it.
                  child: Scaffold(
                    body: SingleChildScrollView(
                        controller: scroll,
                        padding: const EdgeInsets.fromLTRB(32, 40, 32, 32),
                        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: form)),
                      ),
                    bottomNavigationBar: _bar,
                  ),
                ),
              ])
            : Scaffold(
                  body: SingleChildScrollView(
                    controller: scroll,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      ColoredBox(
                        color: kind.pop,
                        child: SafeArea(
                          bottom: false,
                          child: Column(children: [
                            Row(children: [
                              const SizedBox(width: 4),
                              close,
                              const SizedBox(width: 4),
                              Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: heading)),
                              const SizedBox(width: 16),
                            ]),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 6, 20, 26),
                              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: SizedBox(width: double.infinity, child: FittedBox(child: Padding(padding: const EdgeInsets.all(6), child: sign)))),
                            ),
                          ]),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: form)),
                      ),
                    ]),
                  ),
                  bottomNavigationBar: _bar,
                ),
    );
  }
}

/// A titled part of the form.
class PostSection extends StatelessWidget {
  const PostSection(this.title, {super.key, this.sub, required this.children});
  final String title;
  final String? sub;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(title, style: context.text.headlineMedium)),
          if (sub != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(sub!, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted))),
          const SizedBox(height: 14),
          for (final (i, c) in children.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 16), child: c),
        ]),
      );
}

/// Two fields side by side when there's room, stacked when there isn't.
class TwoUp extends StatelessWidget {
  const TwoUp(this.a, this.b, {super.key, this.from = 480});
  final Widget a, b;
  final double from;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) => c.maxWidth >= from
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 14), Expanded(child: b)])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 16), b]),
      );
}

/// Pick one or several. With [icons] the options become tiles; without, they're pills.
class Choices extends StatelessWidget {
  const Choices({super.key, this.label, required this.options, required this.isOn, required this.onPick, this.icons});
  final String? label;
  final Map<String, String> options;
  final Map<String, IconData>? icons;
  final bool Function(String) isOn;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (label != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(label!, style: context.text.titleMedium)),
        LayoutBuilder(builder: (context, c) {
          final perRow = (c.maxWidth / 108).floor().clamp(3, options.length < 3 ? 3 : options.length);
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in options.entries) _option(context, e.key, e.value, icons == null ? null : (c.maxWidth - 8 * (perRow - 1)) / perRow - .01),
          ]);
        }),
      ]);

  Widget _option(BuildContext context, String key, String text, double? width) {
    final on = isOn(key);
    final fg = on ? context.colors.onPrimary : context.colors.onSurface;
    final label = Text(text, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: fg));
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        borderRadius: PRadius.all(14),
        onTap: () => onPick(key),
        child: AnimatedContainer(
          duration: motion(context, 140),
          width: width,
          constraints: const BoxConstraints(minHeight: 46),
          padding: EdgeInsets.symmetric(horizontal: width == null ? 16 : 6, vertical: 12),
          decoration: BoxDecoration(
            color: on ? context.colors.primary : context.colors.surface,
            borderRadius: PRadius.all(14),
            border: Border.all(color: on ? context.colors.primary : context.plaza.line, width: 1.5),
          ),
          child: width == null
              ? label
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icons?[key] ?? Icons.category_outlined, size: 26, color: on ? fg : context.plaza.accentText),
                  const SizedBox(height: 6),
                  text.contains(RegExp(r'[ -]')) ? label : FittedBox(fit: BoxFit.scaleDown, child: label),
                ]),
        ),
      ),
    );
  }
}
