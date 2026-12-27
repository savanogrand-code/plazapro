import 'dart:math' show min;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../utils/image_url.dart';
import '../motion/motion.dart';
export 'plaza_bar.dart';

/// The smallest copy of each photo shown so far. It's on the device already, so a bigger one starts from it.
final _shown = <String, int>{};

/// Network image with a warm placeholder and graceful failure.
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.fit = BoxFit.cover, this.radius = 0, this.icon = Icons.image_outlined, this.zoom = false, this.still = false});
  final String? url;
  final BoxFit fit;
  final double radius;
  final IconData icon;

  /// People will zoom in, so it comes as sharp as the screen.
  final bool zoom;

  /// Changing size all the time: stays with the copy that has been shown.
  final bool still;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: context.plaza.sunken,
      alignment: Alignment.center,
      child: Icon(icon, color: context.plaza.muted, size: 28),
    );
    final url = this.url ?? '';
    final child = url.isEmpty
        ? fallback
        : LayoutBuilder(builder: (context, c) {
            final slot = c.hasBoundedWidth ? c.maxWidth : (c.hasBoundedHeight ? c.maxHeight : 800.0);
            // Phones can have three dots where the eye sees two. The third costs twice the data and shows nothing
            final sharp = min(MediaQuery.devicePixelRatioOf(context), zoom ? 3.0 : slot < 260 ? 2.5 : 2.0);
            final fits = photoWidth(slot * sharp), small = _shown[url] ?? fits, width = still ? small : fits;
            if (width <= small) _shown[url] = width;
            Widget at(int width, [Widget? meanwhile]) => CachedNetworkImage(
                  imageUrl: optimizedImageUrl(url, width: width),
                  httpHeaders: kIsWeb ? null : const {'Accept': 'image/webp,*/*'}, // browsers say so themselves
                  fit: fit,
                  memCacheWidth: width,
                  fadeInDuration: PMotion.fast,
                  placeholder: (_, _) => meanwhile ?? Container(color: context.plaza.sunken),
                  errorWidget: (_, _, _) => meanwhile ?? fallback,
                );
            return small < width ? at(width, at(small)) : at(width);
          });
    return radius == 0 ? child : ClipRRect(borderRadius: PRadius.all(radius), child: child);
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, this.url, required this.initials, this.size = 40});
  final String? url;
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: context.plaza.accentSoft),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: (url?.isNotEmpty ?? false)
          ? NetImage(url, icon: Icons.person_outline)
          : Text(initials,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: size * .36, color: context.plaza.accentText)),
    );
  }
}

/// Selectable filter capsule.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.plaza;
    final fg = selected ? context.colors.onPrimary : context.colors.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      child: Press(
        depth: .06,
        child: AnimatedContainer(
          duration: motion(context, 180),
          decoration: BoxDecoration(color: selected ? context.colors.onSurface : p.sunken, borderRadius: PRadius.all(PRadius.sm)),
          child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: PRadius.all(PRadius.sm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 16, color: selected ? context.colors.surface : fg), const SizedBox(width: 6)],
              Text(label,
                  style: context.text.titleSmall?.copyWith(color: selected ? context.colors.surface : fg)),
            ]),
          ),
        ),
          ),
        ),
      ),
    );
  }
}

class PillRow extends StatelessWidget {
  const PillRow({super.key, required this.options, required this.selected, required this.onSelect});
  final Map<String?, String> options; // value -> label; null = "All"
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final entries = options.entries.toList();
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: PSpace.page,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Pill(
          label: entries[i].value,
          selected: entries[i].key == selected,
          onTap: () => onSelect(entries[i].key),
        ),
      ),
    );
  }
}

enum BadgeTone { accent, verified, neutral, dark }

class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.tone = BadgeTone.neutral, this.icon});
  final String label;
  final BadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.plaza;
    final (bg, fg) = switch (tone) {
      BadgeTone.accent => (p.accentSoft, p.accentText),
      BadgeTone.verified => (p.verifiedSoft, p.verified),
      BadgeTone.dark => (Colors.black.withValues(alpha: .62), Colors.white),
      BadgeTone.neutral => (p.sunken, context.colors.onSurface),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: PRadius.all(PRadius.sm)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 4)],
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg, letterSpacing: .2))),
      ]),
    );
  }
}

/// On the photo of a boosted post. Its owner paid to be seen, so it has to be seen.
class FeaturedSticker extends StatelessWidget {
  const FeaturedSticker({super.key, this.big = false});
  final bool big;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: big ? 10 : 7, vertical: big ? 6 : 4),
        decoration: BoxDecoration(color: const Color(0xFFFFC53D), borderRadius: PRadius.all(big ? 10 : 8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.bolt_rounded, size: big ? 16 : 13, color: PColors.ink),
          const SizedBox(width: 2),
          Text('Featured', style: TextStyle(fontSize: big ? 12.5 : 11, fontWeight: FontWeight.w800, color: PColors.ink)),
        ]),
      );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 28, 8, 10),
        child: Row(children: [
          Expanded(child: Text(title, style: context.text.headlineSmall)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? message, action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(PSpace.xxl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Pop(
              first: true,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: context.plaza.accentSoft, shape: BoxShape.circle),
                child: Icon(icon, size: 32, color: context.plaza.accentText),
              ),
            ),
            const SizedBox(height: PSpace.lg),
            Text(title, style: context.text.headlineSmall, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: PSpace.sm),
              Text(message!, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted), textAlign: TextAlign.center),
            ],
            if (action != null) ...[
              const SizedBox(height: PSpace.xl),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ]),
        ),
      );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.onRetry, this.error});
  final VoidCallback onRetry;
  final Object? error;
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.wifi_off_rounded,
        title: "Couldn't load this",
        message: 'Check your connection and try again.',
        action: 'Retry',
        onAction: onRetry,
      );
}

/// Pulsing skeleton block for loading states.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 16, this.width, this.radius = PRadius.sm});
  final double height;
  final double? width;
  final double radius;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: .7, end: 1.0).animate(_c),
        child: Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(color: context.plaza.sunken, borderRadius: PRadius.all(widget.radius)),
        ),
      );
}

class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.hint, this.onChanged, this.onTap, this.readOnly = false});
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool readOnly;
  @override
  Widget build(BuildContext context) => Padding(
        padding: PSpace.page,
        child: TextField(
          readOnly: readOnly,
          onTap: onTap,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(Icons.search_rounded, color: context.plaza.muted),
          ),
        ),
      );
}

/// Full-screen pictures: swipe between them, pinch to zoom.
void openPhotos(BuildContext context, List<String> photos, int start) {
  Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.black,
    pageBuilder: (_, _, _) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: PageView.builder(
        controller: PageController(initialPage: start),
        itemCount: photos.length,
        itemBuilder: (_, i) => InteractiveViewer(child: Center(child: NetImage(photos[i], fit: BoxFit.contain, zoom: true))),
      ),
    ),
  ));
}
