import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/chat_content.dart';
import '../../core/widgets/ui.dart';
import '../../core/data/models/offer.dart';
import '../../core/utils/format.dart';
import 'chat_tools.dart';
import 'voice_note_player.dart';

/// The inside of a chat bubble.
class ChatBody extends StatelessWidget {
  const ChatBody(this.content, {super.key, required this.id, required this.mine, required this.color, this.offer});
  final Offer? offer;
  final ChatContent content;
  final String id;
  final bool mine;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final soft = color.withValues(alpha: .75);
    return switch (content) {
      ChatVoice(:final note) => VoiceNotePlayer(id: id, note: note, color: color),
      ChatPicture p => _Picture(p, color: soft),
      ChatEnquiry e => _Enquiry(e, mine: mine, color: color),
      ChatOffer() when offer != null => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Labelled(Icons.sell_outlined, mine ? 'You offered' : 'Offer', naira(offer!.amount), color: color, big: true),
          OfferState(offer!, color: color),
        ]),
      ChatOffer(:final amount) => _Labelled(Icons.sell_outlined, mine ? 'You offered' : 'Offer', amount, color: color, big: true),
      ChatMeetUp(:final place) => _Labelled(Icons.place_outlined, mine ? 'You suggested meeting at' : 'Suggested meeting at', place, color: color),
      ChatText(:final text, :final careful) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text, style: context.text.bodyLarge?.copyWith(color: color)),
          if (careful && !mine) ...[
            const SizedBox(height: 6),
            Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.shield_outlined, size: 16, color: context.plaza.accentText),
              const SizedBox(width: 6),
              Flexible(child: Text('See it in person before you pay.', style: TextStyle(fontSize: 13, color: context.plaza.accentText, fontWeight: FontWeight.w600))),
            ]),
          ],
        ]),
    };
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled(this.icon, this.label, this.value, {required this.color, this.big = false});
  final IconData icon;
  final String label, value;
  final Color color;
  final bool big;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 24, color: color),
          const SizedBox(width: 12),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 13, color: color.withValues(alpha: .8))),
              Text(value, style: (big ? context.text.headlineSmall : context.text.titleMedium)?.copyWith(color: color)),
            ]),
          ),
        ]),
      );
}

class _Enquiry extends StatelessWidget {
  const _Enquiry(this.e, {required this.mine, required this.color});
  final ChatEnquiry e;
  final bool mine;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          borderRadius: PRadius.all(PRadius.sm),
          onTap: () => context.push(e.route),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(mine ? 'You asked about' : 'Asking about', style: TextStyle(fontSize: 13, color: color.withValues(alpha: .8))),
            const SizedBox(height: 8),
            Row(children: [
              SizedBox.square(
                dimension: 60,
                child: NetImage(e.photo, radius: PRadius.sm, icon: e.housing ? Icons.apartment_rounded : Icons.storefront_rounded),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(color: color)),
                  if (e.price != null) Text(e.price!, style: context.text.bodyMedium?.copyWith(color: color)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: color.withValues(alpha: .8)),
            ]),
          ]),
        ),
      );
}

class _Picture extends ConsumerWidget {
  const _Picture(this.p, {required this.color});
  final ChatPicture p;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = p.path == null ? null : ref.watch(chatFileLinkProvider(p.path!));
    final url = p.url ?? link?.value;
    if (url == null && !(link?.isLoading ?? false)) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.hide_image_outlined, size: 20, color: color),
        const SizedBox(width: 8),
        Flexible(child: Text('Picture not available', style: TextStyle(color: color))),
      ]);
    }
    return Semantics(
      button: true,
      image: true,
      label: 'Picture. Tap to enlarge',
      child: GestureDetector(
        onTap: url == null ? null : () => openPhotos(context, [url], 0),
        child: SizedBox(width: 236, height: 200, child: url == null ? const Skeleton(height: 200) : NetImage(url, radius: PRadius.sm)),
      ),
    );
  }
}
