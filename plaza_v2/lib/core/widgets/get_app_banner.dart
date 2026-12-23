import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/env.dart';
import '../theme/theme.dart';

/// Thin strip on the lite web build pointing to the Android app.
class GetAppBanner extends StatefulWidget {
  const GetAppBanner({super.key});
  @override
  State<GetAppBanner> createState() => _GetAppBannerState();
}

class _GetAppBannerState extends State<GetAppBanner> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final p = context.plaza;
    return Material(
      color: p.accentSoft,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
          child: Row(children: [
            Icon(Icons.phone_android_rounded, size: 18, color: p.accentText),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Events, tickets and alerts are in the Plaza app',
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurface)),
            ),
            TextButton(
              onPressed: () => launchUrl(Uri.parse(Env.appUrl), mode: LaunchMode.externalApplication),
              child: const Text('Get the app'),
            ),
            IconButton(
              tooltip: 'Hide',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _hidden = true),
              icon: Icon(Icons.close_rounded, size: 18, color: p.muted),
            ),
          ]),
        ),
      ),
    );
  }
}
