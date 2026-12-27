import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/env.dart';
import '../../core/data/repositories/plaza_repository.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/contact.dart';
import '../../core/utils/format.dart';
import '../../core/utils/share.dart';
import '../../core/widgets/ui.dart';
import '../create/post_style.dart';
import 'status_picture.dart';
import 'whatsapp.dart';
import '../../core/motion/plaza_line.dart';

final myShopProvider = FutureProvider.autoDispose<MyShop>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(repoProvider).myShop();
});

/// "Jef's Gadgets & More" → "jefs-gadgets-more", "Ọlá" → "ola"
String linkFrom(String name) {
  const plain = {'a': 'àáâãä', 'e': 'èéêëẹ', 'i': 'ìíîïị', 'o': 'òóôõöọ', 'u': 'ùúûüụ', 'n': 'ñńǹṅ', 's': 'ṣ', 'b': 'ɓ', 'd': 'ɗ', 'k': 'ƙ', 'y': 'ƴ'};
  var n = name.toLowerCase();
  for (final MapEntry(:key, :value) in plain.entries) {
    n = n.replaceAll(RegExp('[$value]'), key);
  }
  final s = n.replaceAll(RegExp("['’\u0300-\u036f]"), '').replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return (s.length > 30 ? s.substring(0, 30) : s).replaceAll(RegExp(r'-+$'), '');
}

/// The seller keeps their WhatsApp; Plaza brings the buyers.
class MyShopScreen extends ConsumerWidget {
  const MyShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(myShopProvider);
    final posts = (ref.watch(myListingsProvider).value ?? const []).where((l) => l.status == 'active').toList();
    return Scaffold(
      appBar: PlazaBar(title: const Text('Plaza + your WhatsApp')),
      body: shop.when(
        loading: () => const PlazaLoader(),
        error: (_, _) => ErrorState(onRetry: () => ref.invalidate(myShopProvider)),
        data: (s) => ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Keep selling on WhatsApp. Let Plaza bring you the buyers.', style: context.text.bodyLarge),
                const SizedBox(height: 18),
                Semantics(container: true, child: _LinkCard(s)),
                const SizedBox(height: 14),
                Semantics(container: true, child: _WhatsAppCard(s)),
                const SizedBox(height: 26),
                Text('Post on your Status', style: context.text.headlineSmall),
                const SizedBox(height: 4),
                Text(posts.isEmpty ? 'When you have something posted, you can turn it into a Status picture here.' : 'Pick one of your posts. We make the picture.', style: context.text.bodyMedium),
                const SizedBox(height: 10),
                for (final l in posts)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: SizedBox.square(dimension: 48, child: NetImage(l.photos.firstOrNull, radius: PRadius.md)),
                      title: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
                      subtitle: Text(naira(l.price)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => openStatusPicture(context, l),
                    ),
                  ),
                if (posts.isEmpty) OutlinedButton(onPressed: () => context.push('/create/item'), child: const Text('Sell something')),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

void _say(BuildContext context, String s) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(s)));

class _LinkCard extends ConsumerStatefulWidget {
  const _LinkCard(this.shop);
  final MyShop shop;
  @override
  ConsumerState<_LinkCard> createState() => _LinkCardState();
}

class _LinkCardState extends ConsumerState<_LinkCard> {
  late final _name = TextEditingController(text: widget.shop.link ?? linkFrom(ref.read(myProfileProvider).value?.fullName ?? ''));
  late bool _editing = widget.shop.link == null;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final link = linkFrom(_name.text);
    if (link.length < 3) return setState(() => _problem = 'Use 3 to 30 letters, numbers or dashes.');
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final got = await ref.read(repoProvider).setShopLink(link);
      _name.text = got;
      ref.invalidate(myShopProvider);
      final me = ref.read(currentUserIdProvider);
      if (me != null) ref.invalidate(shopProvider(me));
      if (mounted) setState(() => _editing = false);
    } catch (e) {
      if (mounted) setState(() => _problem = shopProblem(e, "Couldn't save your link. Check your connection and try again."));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final site = Uri.parse(Env.shareUrl).host, link = widget.shop.link;
    const ink = PColors.ink;
    // On its own colour in light and dark, so the parts inside use the light theme
    return Theme(
      data: postTheme(PlazaTheme.light(), PostKind.item),
      child: Builder(
        builder: (context) => Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: PostKind.item.pop, borderRadius: PRadius.all(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Your shop link', style: signFont(24)),
            const SizedBox(height: 6),
            if (_editing) ...[
              const Text('One link to everything you sell. Pick a short name people will remember.', style: TextStyle(color: ink, fontSize: 15, height: 1.4)),
              const SizedBox(height: 14),
              Text('$site/shop/', style: const TextStyle(color: ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Semantics(container: true, label: 'Shop name', child: TextField(
                controller: _name,
                enabled: !_busy,
                autocorrect: false,
                maxLength: 30,
                style: const TextStyle(color: ink, fontWeight: FontWeight.w600),
                decoration: InputDecoration(hintText: 'jefs-gadgets', counterText: '', errorText: _problem, errorMaxLines: 3),
                onSubmitted: (_) => _save(),
              )),
              const SizedBox(height: 12),
              FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : link == null ? 'Get my link' : 'Save')),
              if (link != null) TextButton(onPressed: _busy ? null : () => setState(() {
                _editing = false;
                _problem = null;
              }), child: const Text('Keep the old one')),
            ] else ...[
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('$site/shop/$link', style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700))),
              const SizedBox(height: 4),
              const Text('Put it in your WhatsApp bio, your Status and your groups.', style: TextStyle(color: ink, fontSize: 15, height: 1.4)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: '${Env.shareUrl}/shop/$link'));
                      if (context.mounted) _say(context, 'Link copied');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    label: const Text('Copy'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (c) => FilledButton.icon(
                      onPressed: () => sharePlaza(c, path: '/shop/$link', text: 'See everything I sell on Plaza'),
                      icon: const Icon(Icons.ios_share_rounded, size: 20),
                      label: const Text('Share'),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                TextButton(onPressed: () => context.push('/shop/$link'), child: const Text('See my shop')),
                TextButton(onPressed: () => setState(() => _editing = true), child: const Text('Change name')),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

class _WhatsAppCard extends ConsumerStatefulWidget {
  const _WhatsAppCard(this.shop);
  final MyShop shop;
  @override
  ConsumerState<_WhatsAppCard> createState() => _WhatsAppCardState();
}

class _WhatsAppCardState extends ConsumerState<_WhatsAppCard> {
  late final _phone = TextEditingController(text: switch (intlNumber(widget.shop.whatsapp ?? ref.read(myProfileProvider).value?.phoneNumber)) { null => '', final n => '+$n' });
  late bool _on = widget.shop.on;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save(bool on) async {
    final n = intlNumber(_phone.text);
    if (on && n == null) return setState(() => _problem = 'Enter your WhatsApp number first.');
    final before = _on;
    setState(() {
      _busy = true;
      _problem = null;
      _on = on;
    });
    try {
      await ref.read(repoProvider).setShopWhatsapp(n ?? intlNumber(widget.shop.whatsapp), on);
      ref.invalidate(myShopProvider);
      final me = ref.read(currentUserIdProvider);
      if (me != null) ref.invalidate(shopProvider(me));
      if (mounted) _say(context, on ? 'Buyers can now WhatsApp you' : 'The WhatsApp button is off');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _problem = shopProblem(e, "Couldn't save. Check your connection and try again.");
        _on = before;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = intlNumber(_phone.text), changed = _on && n != null && n != widget.shop.whatsapp;
    final opened = widget.shop.opened;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _on,
            onChanged: _busy ? null : _save,
            title: Text('Buyers can WhatsApp me', style: context.text.titleLarge),
            subtitle: const Text('Adds a WhatsApp button to your posts and your shop'),
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(child: Text('Your WhatsApp number', style: context.text.labelLarge)),
          const SizedBox(height: 6),
          Semantics(container: true, label: 'Your WhatsApp number', child: TextField(
            controller: _phone,
            enabled: !_busy,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(hintText: '0803 123 4567', errorText: _problem, errorMaxLines: 3),
            onChanged: (_) => setState(() => _problem = null),
          )),
          if (changed) ...[const SizedBox(height: 10), FilledButton(onPressed: _busy ? null : () => _save(true), child: const Text('Save number'))],
          const SizedBox(height: 12),
          Text('Only people who are signed in can open it. Use your own number, or your business one.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
          if (opened > 0) ...[
            const SizedBox(height: 12),
            Row(children: [
              Icon(Icons.trending_up_rounded, color: context.plaza.verified),
              const SizedBox(width: 8),
              Expanded(child: Text(opened == 1 ? '1 person opened your WhatsApp from Plaza this week' : '$opened people opened your WhatsApp from Plaza this week', style: context.text.titleMedium)),
            ]),
          ],
        ]),
      ),
    );
  }
}
