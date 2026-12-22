import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../router/web_links.dart';
import '../theme/theme.dart';

/// Shown when a visitor tries to message, buy or save without an account.
Future<void> showSignInPrompt(BuildContext context, String title) {
  final from = GoRouterState.of(context).uri.toString();
  return showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: sheet.text.headlineSmall),
            const SizedBox(height: 6),
            Text('It takes a minute. Browsing stays free without an account.',
                style: sheet.text.bodyMedium?.copyWith(color: sheet.plaza.muted)),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                Navigator.pop(sheet);
                context.push(withReturn('/sign-up', from));
              },
              child: const Text('Create account'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(sheet);
                context.push(withReturn('/sign-in', from));
              },
              child: const Text('Sign in'),
            ),
          ]),
        ),
      ),
    );
}
