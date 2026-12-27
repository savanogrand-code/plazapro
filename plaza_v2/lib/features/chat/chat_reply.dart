import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';
import '../../core/data/models/models.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/chat_content.dart';

/// Pull a message to the right to answer it, or hold it for more. Shines for a moment when [lit].
class MessageTouch extends StatefulWidget {
  const MessageTouch({super.key, required this.child, required this.onReply, this.copy, this.lit = false});
  final Widget child;

  /// Null when writing isn't possible.
  final VoidCallback? onReply;

  /// Words that can be copied.
  final String? copy;
  final bool lit;
  @override
  State<MessageTouch> createState() => _MessageTouchState();
}

class _MessageTouchState extends State<MessageTouch> {
  double _x = 0;
  bool _held = false;

  void _end() {
    if (_x >= 48) widget.onReply?.call();
    setState(() {
      _x = 0;
      _held = false;
    });
  }

  Future<void> _more(Offset at) async {
    if (widget.onReply == null && widget.copy == null) return;
    HapticFeedback.selectionClick().ignore();
    final screen = Overlay.of(context).context.size!;
    final pick = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(at.dx, at.dy, screen.width - at.dx, screen.height - at.dy),
      items: [
        if (widget.onReply != null) const PopupMenuItem(value: 'reply', child: Row(children: [Icon(Icons.reply_rounded), SizedBox(width: 12), Text('Reply')])),
        if (widget.copy != null) const PopupMenuItem(value: 'copy', child: Row(children: [Icon(Icons.copy_rounded), SizedBox(width: 12), Text('Copy')])),
      ],
    );
    if (!mounted) return;
    if (pick == 'reply') widget.onReply!();
    if (pick == 'copy') await Clipboard.setData(ClipboardData(text: widget.copy!));
  }

  @override
  Widget build(BuildContext context) => Semantics(
        customSemanticsActions: {if (widget.onReply != null) const CustomSemanticsAction(label: 'Reply'): widget.onReply!},
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onLongPressStart: (d) => _more(d.globalPosition),
          onSecondaryTapUp: (d) => _more(d.globalPosition),
          onHorizontalDragStart: widget.onReply == null ? null : (_) => setState(() => _held = true),
          onHorizontalDragUpdate: widget.onReply == null
              ? null
              : (d) {
                  final before = _x;
                  setState(() => _x = (_x + d.delta.dx).clamp(0, 72));
                  if (before < 48 && _x >= 48) HapticFeedback.selectionClick().ignore();
                },
          onHorizontalDragEnd: widget.onReply == null ? null : (_) => _end(),
          onHorizontalDragCancel: widget.onReply == null ? null : () => setState(() => _x = 0),
          child: AnimatedContainer(
            duration: PMotion.base,
            color: widget.lit ? context.plaza.accentSoft : context.plaza.accentSoft.withValues(alpha: 0),
            child: Stack(alignment: Alignment.centerLeft, children: [
              if (_x > 0) Opacity(opacity: (_x / 48).clamp(0, 1), child: Icon(Icons.reply_rounded, color: context.plaza.accentText)),
              AnimatedContainer(duration: _held ? Duration.zero : PMotion.fast, transform: Matrix4.translationValues(_x, 0, 0), child: widget.child),
            ]),
          ),
        ),
      );
}

/// The message being answered: above the message box, and inside the answer's bubble.
class QuotedMessage extends StatelessWidget {
  const QuotedMessage({super.key, required this.message, required this.name, required this.color, this.onTap});

  /// Null when it isn't there any more.
  final Message? message;
  final String name;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        child: Material(
          color: color.withValues(alpha: .1),
          borderRadius: PRadius.all(PRadius.sm),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
              decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 3))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(message == null ? 'Reply' : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
                Text(message == null ? 'This message was removed' : messagePreview(message!.content), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: color.withValues(alpha: .85))),
              ]),
            ),
          ),
        ),
      );
}
