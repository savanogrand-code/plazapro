import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/config/env.dart';
import '../../core/data/models/models.dart';
import '../../core/data/repositories/plaza_repository.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/contact.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/sign_in_prompt.dart';

/// By shop name or by the person's id.
final shopProvider = FutureProvider.autoDispose.family<Shop?, String>((ref, linkOrId) => ref.watch(repoProvider).shop(linkOrId), retry: (_, _) => null);

/// What the server says, when it says something a person can use.
String shopProblem(Object e, String other) =>
    e is PostgrestException && const {'link_shape', 'link_taken', 'link_limit', 'no_phone', 'blocked', 'suspended', 'whatsapp_off', 'whatsapp_limit'}.contains(e.hint) ? e.message : other;

/// What the buyer sends. It says where they saw it, so the seller knows Plaza brought them.
String whatsAppHello(String? name, Listing? l) {
  final hi = name == null ? 'Hi' : 'Hi ${name.trim().split(RegExp(r'\s+')).first}';
  if (l == null) return "$hi, I found you on Plaza. I'd like to ask about what you sell.";
  final home = l.kind == ListingKind.housing;
  return '$hi, I saw "${l.title.trim()}" for ${naira(l.price)} on Plaza. Is it still available?\n${Env.shareUrl}/${home ? 'housing' : 'market'}/${l.id}';
}

/// Shown only for people who turned WhatsApp on.
class WhatsAppButton extends ConsumerWidget {
  const WhatsAppButton({super.key, required this.owner, this.name, this.listing, this.label = 'WhatsApp'});
  final String owner, label;
  final String? name;
  final Listing? listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: context.plaza.verifiedSoft, foregroundColor: context.plaza.verified),
        onPressed: () => ref.read(currentUserIdProvider) == null
            ? showSignInPrompt(context, 'Sign in to chat on WhatsApp')
            : showModalBottomSheet<void>(context: context, showDragHandle: true, isScrollControlled: true, builder: (_) => _Sheet(owner: owner, name: name, listing: listing)),
        icon: const Icon(Icons.chat_rounded, size: 20),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      );
}

/// Fetches the number while the buyer reads, so WhatsApp opens on their tap. Browsers block it otherwise.
class _Sheet extends ConsumerStatefulWidget {
  const _Sheet({required this.owner, this.name, this.listing});
  final String owner;
  final String? name;
  final Listing? listing;

  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  String? _number, _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final n = await ref.read(repoProvider).openWhatsapp(widget.owner, post: widget.listing?.id);
      if (mounted) setState(() => _number = n);
    } catch (e) {
      if (mounted) setState(() => _problem = shopProblem(e, "Couldn't get the number. Check your connection and try again."));
    }
  }

  @override
  Widget build(BuildContext context) {
    final hello = whatsAppHello(widget.name, widget.listing);
    final home = widget.listing?.kind == ListingKind.housing;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Chat on WhatsApp', style: context.text.headlineSmall),
          const SizedBox(height: 12),
          Text('Your message', style: context.text.labelLarge?.copyWith(color: context.plaza.muted)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.plaza.verifiedSoft, borderRadius: PRadius.all(PRadius.lg)),
            child: Text(hello, style: context.text.bodyLarge),
          ),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.shield_outlined, size: 20, color: context.plaza.accentText),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "Plaza can't see WhatsApp chats, so we can't check what is said there. ${home ? 'Inspect the place' : 'See the item'} before you pay anything.",
                style: context.text.bodyMedium,
              ),
            ),
          ]),
          const SizedBox(height: 18),
          if (_problem != null)
            Semantics(liveRegion: true, child: Text(_problem!, textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: context.colors.error)))
          else
            FilledButton.icon(
              onPressed: _number == null
                  ? null
                  : () {
                      openWhatsApp(context, _number!, hello);
                      Navigator.pop(context);
                    },
              icon: const Icon(Icons.chat_rounded, size: 20),
              label: Text(_number == null ? 'One moment…' : 'Open WhatsApp'),
            ),
        ]),
      ),
    );
  }
}

/// A row that leads to one of the seller's tools.
class StatusTile extends StatelessWidget {
  const StatusTile({super.key, required this.title, required this.sub, required this.onTap, this.icon = Icons.auto_awesome_mosaic_rounded});
  final String title, sub;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        color: context.plaza.verifiedSoft,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Icon(icon, color: context.plaza.verified, size: 28),
          title: Text(title, style: context.text.titleMedium),
          subtitle: Text(sub, style: context.text.bodyMedium),
          trailing: Icon(Icons.chevron_right_rounded, color: context.plaza.verified),
        ),
      );
}
