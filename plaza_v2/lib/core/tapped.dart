import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final _tapped = <String, Object>{};

/// Opens the page of a post that is already on the screen. Lists carry everything the page shows,
/// so it opens at once and the server's newest version replaces it a moment later.
void openPost(BuildContext context, String path, String id, Object post) {
  _tapped[id] = post;
  context.push(path);
}

extension TappedFirst<T extends Object> on AsyncValue<T?> {
  /// The post as it was in the list, while the server hasn't answered or can't be reached.
  AsyncValue<T?> orTapped(String id) => switch (_tapped[id]) {
        final T post when !hasValue => AsyncData<T?>(post),
        _ => this,
      };
}
