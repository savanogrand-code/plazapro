import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Takes someone home when there is no page behind this one: after opening a link, an alert, or a refresh.
class HomeButton extends StatelessWidget {
  const HomeButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(tooltip: 'Home', icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.go('/'));
}

bool _alone(BuildContext context) => !(ModalRoute.of(context)?.impliesAppBarDismissal ?? false);

/// Back to the page before, or to [home] when there is none.
void leavePage(BuildContext context, [String home = '/']) => context.canPop() ? context.pop() : context.go(home);

/// The top bar of every page that isn't a tab. It always has a way out.
class PlazaBar extends StatelessWidget implements PreferredSizeWidget {
  const PlazaBar({super.key, this.leading, this.title, this.actions, this.bottom, this.backgroundColor, this.foregroundColor, this.titleSpacing, this.toolbarHeight});
  final Widget? leading, title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final Color? backgroundColor, foregroundColor;
  final double? titleSpacing, toolbarHeight;

  @override
  Size get preferredSize => Size.fromHeight((toolbarHeight ?? kToolbarHeight) + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) => AppBar(
        leading: leading ?? (_alone(context) ? const HomeButton() : null),
        title: title,
        actions: actions,
        bottom: bottom,
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        titleSpacing: titleSpacing,
        toolbarHeight: toolbarHeight,
      );

  /// For pages with a bar that folds away.
  static Widget? wayOut(BuildContext context) => _alone(context) ? const HomeButton() : null;
}
