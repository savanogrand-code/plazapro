import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const _Wordmark(),
                const SizedBox(height: 28),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: PRadius.all(PRadius.xl),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFE7C79A), Color(0xFFB86B00), Color(0xFF5A3300)],
                      ),
                    ),
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final (icon, label) in const [
                        (Icons.home_work_outlined, 'Verified lodges near campus'),
                        (Icons.storefront_outlined, 'Buy & sell with students'),
                        (Icons.forum_outlined, 'Chat safely in-app'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), borderRadius: PRadius.all(PRadius.sm)),
                              child: Icon(icon, color: Colors.white, size: 18),
                            ),
                            const SizedBox(width: 12),
                            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
                          ]),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(height: 28),
                Text('Campus life,\nall in one place.', style: context.text.displaySmall),
                const SizedBox(height: 10),
                Text('Housing, marketplace and roommates for the FULAFIA community.',
                    style: context.text.bodyLarge?.copyWith(color: context.plaza.muted)),
                const SizedBox(height: 24),
                SizedBox(width: double.infinity, child: FilledButton(onPressed: () => context.push('/sign-up'), child: const Text('Create account'))),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => context.push('/sign-in'), child: const Text('I already have an account'))),
                const SizedBox(height: 16),
                Center(
                  child: Text('A product of BT-LINKS CYBER VENTURES', style: context.text.bodySmall),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: context.colors.primary, borderRadius: PRadius.all(10)),
          child: Text('P', style: context.text.headlineSmall?.copyWith(color: Colors.white, height: 1)),
        ),
        const SizedBox(width: 10),
        Text('Plaza', style: context.text.headlineMedium),
      ]);
}
