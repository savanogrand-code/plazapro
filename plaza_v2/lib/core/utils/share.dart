import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../config/env.dart';

/// Shares a public link (go.plazapro.shop/...) that previews nicely on
/// WhatsApp and opens the app. [path] matches the app route, e.g. `/housing/{id}`.
Future<void> sharePlaza(BuildContext context, {required String path, required String text}) async {
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(ShareParams(
    text: '$text\n${Env.shareUrl}$path',
    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
  ));
}
