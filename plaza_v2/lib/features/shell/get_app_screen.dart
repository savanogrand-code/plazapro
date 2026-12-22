import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/plaza_logo.dart';

/// Lite web: shown for things that only work in the Android app, and for
/// links that lead nowhere.
class GetAppScreen extends StatelessWidget {
  const GetAppScreen({super.key, this.notFound = false});
  final bool notFound;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              const Align(alignment: Alignment.centerLeft, child: PlazaMark(size: 40)),
              const SizedBox(height: 20),
              Text(notFound ? 'We can\'t find that page' : 'This one is in the Plaza app', style: context.text.headlineLarge),
              const SizedBox(height: 8),
              Text(
                notFound && !Env.lite
                    ? 'The link may be old or the item was removed.'
                    : notFound
                    ? 'The link may be old. If it was for food, study materials, services or tickets, try the Plaza app.'
                    : 'Posting, payments, events, tickets and verification work in the Android app. You can browse and chat here.',
                style: context.text.bodyLarge?.copyWith(color: context.plaza.muted),
              ),
              const SizedBox(height: 24),
              if (Env.lite)
                FilledButton(
                  onPressed: () => launchUrl(Uri.parse(Env.appUrl), mode: LaunchMode.externalApplication),
                  child: const Text('Get the Android app'),
                ),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => context.go('/'), child: const Text('Go to home')),
            ],
          ),
        ),
      ),
    ),
  );
}
