import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/plaza_logo.dart';
import 'update.dart';

final updaterProvider = Provider<Updater>((ref) => const Updater());

/// Covers the app when the phone has an older one than the newest. The app stays alive underneath.
class UpdateGate extends ConsumerStatefulWidget {
  const UpdateGate({super.key, required this.child, this.now = DateTime.now});
  final Widget child;
  final DateTime Function() now;
  @override
  ConsumerState<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends ConsumerState<UpdateGate> with WidgetsBindingObserver {
  AppUpdate? _update;
  DateTime? _left;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _check() async {
    final u = await ref.read(updaterProvider).check();
    if (mounted && u != null && u.build != _update?.build) setState(() => _update = u);
  }

  // A short trip out is often Paystack, the camera or WhatsApp. Don't get in the way of that.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _left = widget.now();
    if (state == AppLifecycleState.resumed && _left != null) {
      if (widget.now().difference(_left!) >= const Duration(minutes: 30)) _check();
      _left = null;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
    ExcludeFocus(excluding: _update != null, child: ExcludeSemantics(excluding: _update != null, child: widget.child)),
    if (_update != null) Positioned.fill(child: UpdateScreen(_update!, key: ValueKey(_update!.build))),
  ]);
}

class UpdateScreen extends ConsumerStatefulWidget {
  const UpdateScreen(this.update, {super.key});
  final AppUpdate update;
  @override
  ConsumerState<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends ConsumerState<UpdateScreen> {
  double? _done; // null: not downloading
  String? _path, _problem;

  Future<void> _go() async {
    final updater = ref.read(updaterProvider);
    setState(() => (_problem = null, _done = 0));
    try {
      _path = await updater.download(widget.update, (d) {
        // Once per percent is enough.
        if (mounted && (d * 100).floor() != ((_done ?? 0) * 100).floor()) setState(() => _done = d);
      });
    } catch (_) {
      if (mounted) setState(() => (_done = null, _problem = "The download didn't finish. Check your connection and free space, then try again."));
      return;
    }
    try {
      await updater.install(_path!);
      if (mounted) setState(() => _done = null);
    } catch (_) {
      if (mounted) setState(() => (_done = null, _problem = "Your phone didn't open the update. Download it in your browser instead."));
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.update, muted = context.text.bodyMedium?.copyWith(color: context.plaza.muted);
    final busy = _done != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
              const Align(alignment: Alignment.centerLeft, child: PlazaMark(size: 40)),
              const SizedBox(height: 20),
              Text('Update Plaza', style: context.text.headlineLarge),
              const SizedBox(height: 8),
              Text('Version ${u.version} is out. Update to keep using Plaza. You stay signed in.', style: context.text.bodyLarge?.copyWith(color: context.plaza.muted)),
              if (u.notes.isNotEmpty) const SizedBox(height: 16),
              for (final n in u.notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(n, style: context.text.bodyMedium))]),
                ),
              const SizedBox(height: 24),
              if (busy) ...[
                LinearProgressIndicator(value: _done, minHeight: 8, backgroundColor: context.plaza.muted.withValues(alpha: .2), borderRadius: BorderRadius.circular(4), semanticsLabel: 'Download'),
                const SizedBox(height: 8),
                Text(_done! < 1 ? 'Downloading… ${(_done! * 100).floor()}% of ${(u.size / 1e6).ceil()} MB' : 'Checking the file…', style: muted),
              ] else ...[
                FilledButton(onPressed: _go, child: Text(_path == null ? 'Update now (${(u.size / 1e6).ceil()} MB)' : 'Install')),
                const SizedBox(height: 10),
                Text('If your phone asks, allow Plaza to install apps. Plaza may close when you do: open it again and tap Update. It won\'t download twice.', style: muted),
              ],
              if (_problem != null) ...[
                const SizedBox(height: 12),
                Text(_problem!, style: context.text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(onPressed: () => launchUrl(u.url, mode: LaunchMode.externalApplication), child: const Text('Download in the browser')),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
