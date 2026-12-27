import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/ui.dart';
import '../../core/motion/plaza_line.dart';

/// Shows [builder] once its deferred library has loaded. On the web this keeps
/// rarely used screens out of the first download; on Android it is instant.
class Deferred extends StatefulWidget {
  const Deferred(this.load, this.builder, {super.key, this.inline = false});
  final Future<void> Function() load;
  final WidgetBuilder builder;

  /// True for a part of a page: shows nothing (not a full page) while loading.
  final bool inline;

  @override
  State<Deferred> createState() => _DeferredState();
}

class _DeferredState extends State<Deferred> {
  late final Future<void> _loaded = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _loaded,
        builder: (context, s) {
          if (s.connectionState == ConnectionState.done && !s.hasError) return widget.builder(context);
          if (widget.inline) return const SizedBox.shrink();
          return Scaffold(
            appBar: AppBar(),
            body: s.hasError
                // Bad network, or a newer version replaced these files: reload picks it up.
                ? ErrorState(onRetry: () => launchUrl(Uri.base, webOnlyWindowName: '_self'))
                : const PlazaLoader(),
          );
        },
      );
}
