import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'providers.dart';
import 'seen.dart';
import 'theme/theme.dart';

/// How many posts come at a time.
const feedPage = 24;

/// What has been loaded of a long list so far.
class Feed<T> {
  const Feed(this.items, {this.more = false, this.loading = false, this.failed = false, this.early = false, this.offline = false});
  final List<T> items;

  /// There is more on the server; it's being fetched; the last try didn't work.
  final bool more, loading, failed;

  /// These are from last time: the server is being asked, or can't be reached.
  final bool early, offline;

  /// "24+ items" until the end is reached.
  String count(String one, String many) =>
      offline ? 'No connection. This is from last time.' : '${items.length}${more ? '+' : ''} ${items.length == 1 && !more ? one : many}';
}

/// Where a list comes from: [name] remembers its first page on this device (null: not worth it), [rows] asks the
/// server for [feedPage] posts after the first `from`.
typedef FeedSource = ({String? name, Future<Rows> Function(int from) rows});

/// A list that grows as people scroll. Opens with what was seen last time. Posts of people I blocked are left out.
class FeedNotifier<T> extends AsyncNotifier<Feed<T>> {
  FeedNotifier(this._open, {required this.read, required this.id, required this.owner});

  /// Watches what the list depends on.
  final FeedSource Function(Ref ref) _open;
  final T Function(Map<String, dynamic>) read;
  final String Function(T) id;
  final String? Function(T) owner;

  late Future<Rows> Function(int from) _rows;
  Set<String> _gone = const {};
  int _from = 0, _run = 0;

  @override
  Future<Feed<T>> build() async {
    final run = ++_run;
    final (:name, :rows) = _open(ref);
    _rows = rows;
    final last = seenRows(name, read) ?? const [];
    final had = (ref.isRefresh ? state.value?.items : null) ?? <T>[];
    final gone = ref.watch(blockedProvider.future);
    final known = ref.read(blockedProvider).value;
    _gone = known ?? const {};
    // Not before we know who is blocked
    if (last.isNotEmpty && known != null && !ref.isRefresh) state = AsyncData(Feed(_keep(const [], last), more: true, early: true));
    try {
      final asked = askNow(() => rows(0)); // together with the blocked list, not after it
      _gone = await gone;
      final now = await asked;
      if (name != null) keepSeen(name, now);
      if (run == _run) _from = now.length;
      return Feed(_keep(const [], [for (final r in now) read(r)]), more: now.length >= feedPage);
    } catch (_) {
      final old = had.isEmpty ? last : had;
      if (old.isEmpty) rethrow;
      if (run == _run) askAgainSoon(ref);
      return Feed(_keep(const [], old), offline: true);
    }
  }

  /// A new post moves the others down, so the next page can start with one already shown.
  List<T> _keep(List<T> had, List<T> rows) {
    final seen = {for (final x in had) id(x)};
    return [...had, for (final x in rows) if (!_gone.contains(owner(x)) && seen.add(id(x))) x];
  }

  Future<void> more({bool again = false}) async {
    final now = state.value;
    if (now == null || state.isLoading || now.early || !now.more || now.loading || (now.failed && !again)) return;
    final run = _run;
    state = AsyncData(Feed(now.items, more: true, loading: true));
    try {
      final rows = await _rows(_from);
      if (run != _run || !ref.mounted) return; // refreshed meanwhile
      _from += rows.length;
      state = AsyncData(Feed(_keep(now.items, [for (final r in rows) read(r)]), more: rows.length >= feedPage));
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

/// The last thing in the list: a spinner, a way to try again, that this is from last time, or just room for the bar below.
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
              : feed.offline
              ? Text('No connection. This is from last time.', textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted))
              : SizedBox(height: 28, child: feed.more ? const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.4))) : null),
        ),
      );
}
