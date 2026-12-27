import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/env.dart';
import '../../core/router/web_links.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/plaza_logo.dart';
import 'welcome_showcase.dart';
import '../../core/motion/plaza_line.dart';

/// First screen for visitors: what is on Plaza, one line, and the way in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final from = returnPath(GoRouterState.of(context).uri);
    List<Widget> content(Widget showcase) => [
          Row(children: [
            const DrawnMark(size: 30, child: PlazaMark(size: 30)),
            const SizedBox(width: 8),
            Text('Plaza', style: context.text.headlineMedium),
          ]),
          const SizedBox(height: 18),
          showcase,
          const SizedBox(height: 22),
          Text('Wetin you dey find?\nE dey Plaza.',
              style: context.text.headlineLarge?.copyWith(fontSize: 32, height: 1.12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('Lodge, roommate, market. All around campus.',
              style: context.text.bodyLarge?.copyWith(color: context.plaza.muted)),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: () => context.push(withReturn('/sign-up', from)), child: const Text('Create account')),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(onPressed: () => context.push(withReturn('/sign-in', from)), child: const Text('Sign in')),
          ),
          if (Env.lite)
            Center(child: TextButton(onPressed: () => context.go('/'), child: const Text('Look around first'))),
        ];

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: LayoutBuilder(builder: (context, box) {
              const pad = EdgeInsets.fromLTRB(20, 16, 20, 12);
              // Short windows and large text scroll instead of squeezing the photos.
              final needed = 330 * MediaQuery.textScalerOf(context).scale(1) + 310;
              return box.maxHeight >= needed
                  ? Padding(
                      padding: pad,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: content(const Expanded(child: WelcomeShowcase()))),
                    )
                  : SingleChildScrollView(
                      padding: pad,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: content(const SizedBox(height: 320, child: WelcomeShowcase()))),
                    );
            }),
          ),
        ),
      ),
    );
  }
}
