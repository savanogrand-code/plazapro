import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'providers.dart';
import 'theme/theme.dart';

/// How many posts come at a time.
const feedPage = 24;

/// What has been loaded of a long list so far.
class Feed<T> {
  const Feed(this.items, {this.more = false, this.loading = false, this.failed = false});
  final List<T> items;

  /// There is more on the server; it's being fetched; the last try didn't work.
  final bool more, loading, failed;

  /// "24+" until the end is reached.
  String get count => '${items.length}${more ? '+' : ''}';
}

/// A list that grows as people scroll. Posts of people I blocked are left out.
class FeedNotifier<T> extends AsyncNotifier<Feed<T>> {
  FeedNotifier(this._open, {required this.id, required this.owner});

  /// Watches what the list depends on, and returns how to fetch [feedPage] posts after the first `from`.
  final Future<List<T>> Function(int from) Function(Ref ref) _open;
  final String Function(T) id;
  final String? Function(T) owner;

  late Future<List<T>> Function(int from) _fetch;
  Set<String> _gone = const {};
  int _from = 0, _run = 0;

  @override
  Future<Feed<T>> build() async {
    final run = ++_run;
    _fetch = _open(ref);
    _gone = await ref.watch(blockedProvider.future);
    final rows = await _fetch(0);
    if (run == _run) _from = rows.length;
    return Feed(_keep(const [], rows), more: rows.length >= feedPage);
  }

  /// A new post moves the others down, so the next page can start with one already shown.
  List<T> _keep(List<T> had, List<T> rows) {
    final seen = {for (final x in had) id(x)};
    return [...had, for (final x in rows) if (!_gone.contains(owner(x)) && seen.add(id(x))) x];
  }

  Future<void> more({bool again = false}) async {
    final now = state.value;
    if (now == null || state.isLoading || !now.more || now.loading || (now.failed && !again)) return;
    final run = _run;
    state = AsyncData(Feed(now.items, more: true, loading: true));
    try {
      final rows = await _fetch(_from);
      if (run != _run || !ref.mounted) return; // refreshed meanwhile
      _from += rows.length;
      state = AsyncData(Feed(_keep(now.items, rows), more: rows.length >= feedPage));
    } catch (_) {
      if (run == _run && ref.mounted) state = AsyncData(Feed(now.items, more: true, failed: true));
    }
  }
}

/// Around a scrolling list: asks for the next page a screen or so before the end.
class MoreOnScroll extends StatelessWidget {
  const MoreOnScroll({super.key, required this.onMore, required this.child});
  final VoidCallback onMore;
  final Widget child;

  bool _look(int depth, ScrollMetrics m) {
    if (depth == 0 && m.axis == Axis.vertical && m.extentAfter < 900) onMore();
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _look(n.depth, n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(onNotification: (n) => _look(n.depth, n.metrics), child: child),
      );
}

/// The last thing in the list: a spinner, a way to try again, or just room for the bar below.
class FeedEnd extends StatelessWidget {
  const FeedEnd(this.feed, {super.key, required this.onRetry});
  final Feed<Object?> feed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          child: feed.failed
              ? Column(children: [
                  Text('The rest didn’t load.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
                ])
              : SizedBox(height: 28, child: feed.more ? const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.4))) : null),
        ),
      );
}
