import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/env.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/plaza_logo.dart';

/// First screen for visitors: the brand on its own dark ground, quiet and direct.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const _bg = Color(0xFF0B0A09);
  static const _muted = Color(0xFF9C948A);

  @override
  Widget build(BuildContext context) {
    final serif = context.text.displayMedium;
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Spacer(flex: 3),
                const PlazaMark(size: 88),
                const SizedBox(height: 28),
                Text('Plaza', style: serif?.copyWith(color: PColors.gold, fontSize: 52, height: 1)),
                const SizedBox(height: 14),
                Text('Lodges, the student market and roommates for FULAFIA, in one place.',
                    style: context.text.bodyLarge?.copyWith(color: PColors.bone, height: 1.5)),
                const SizedBox(height: 28),
                for (final line in const ['Verified lodges near campus', 'Buy and sell with students', 'Message sellers and hosts in the app'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      Container(width: 14, height: 1, color: PColors.gold),
                      const SizedBox(width: 12),
                      Text(line, style: context.text.bodyMedium?.copyWith(color: _muted)),
                    ]),
                  ),
                const Spacer(flex: 4),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: PColors.gold, foregroundColor: _bg),
                    onPressed: () => context.push('/sign-up'),
                    child: const Text('Create account'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PColors.bone,
                      side: const BorderSide(color: Color(0xFF3A342D)),
                    ),
                    onPressed: () => context.push('/sign-in'),
                    child: const Text('Sign in'),
                  ),
                ),
                if (Env.lite) ...[
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      style: TextButton.styleFrom(foregroundColor: PColors.gold),
                      onPressed: () => context.go('/'),
                      child: const Text('Browse without an account'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Center(
                  child: Text('A product of BT-LINKS CYBER VENTURES',
                      style: context.text.labelSmall?.copyWith(color: const Color(0xFF6E675F), letterSpacing: .6)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
