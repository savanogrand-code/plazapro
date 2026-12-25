import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/data/models/models.dart';
import 'package:plaza/core/feed.dart';
import 'package:plaza/core/providers.dart';
import 'package:plaza/core/seen.dart';
import 'package:plaza/core/seen_io.dart' as store;

Rows posts(Iterable<int> ids, {String by = 'ada'}) => [for (final i in ids) {'id': '$i', 'by': by}];

/// A list whose answers the test hands out one by one.
class Server {
  final asked = <Completer<Rows>>[];
  Future<Rows> rows(int from) => (asked..add(Completer())).last.future;
}

typedef Post = ({String id, String by});

void main() {
  late Server server;
  late ProviderContainer app;
  late List<Feed<Post>> shown;

  final feed = AsyncNotifierProvider<FeedNotifier<Post>, Feed<Post>>(() => FeedNotifier((ref) => (name: 'test.list', rows: server.rows),
      read: (j) => (id: j['id'] as String, by: j['by'] as String), id: (p) => p.id, owner: (p) => p.by));

  ProviderContainer open({FutureOr<Set<String>> Function()? blocked}) => app = ProviderContainer(
        retry: (_, _) => null,
        overrides: [blockedProvider.overrideWith(() => SeenNotifier((_, _) => (blocked ?? () => const <String>{})()))],
      )..listen(feed, (_, now) {
          if (now case AsyncData(:final value) when !now.isLoading) shown.add(value);
        }, fireImmediately: true, onError: (_, _) {});

  List<String> ids(Feed<Post> f) => [for (final p in f.items) p.id];
  Future<void> settle() => Future.delayed(const Duration(milliseconds: 5));

  setUp(() {
    store.useFolder(Directory.systemTemp.createTempSync('seen'));
    server = Server();
    shown = [];
  });
  tearDown(() => app.dispose());

  test('opens with last time, then shows and remembers what the server says now', () async {
    keepSeen('test.list', posts([1, 2]));
    open();
    await settle();
    expect(ids(app.read(feed).value!), ['1', '2']);
    expect(app.read(feed).value!.early, isTrue);

    server.asked.single.complete(posts([3, 1, 2]));
    await settle();
    expect(ids(app.read(feed).value!), ['3', '1', '2']);
    expect(app.read(feed).value!.early, isFalse);
    expect(seenRows('test.list', (r) => r['id']), ['3', '1', '2']);
  });

  test('posts of people I blocked are left out of both', () async {
    keepSeen('test.list', [...posts([1]), ...posts([2], by: 'bad')]);
    open(blocked: () => {'bad'});
    await settle();
    expect(ids(app.read(feed).value!), ['1']);
    server.asked.single.complete([...posts([4], by: 'bad'), ...posts([5])]);
    await settle();
    expect(ids(app.read(feed).value!), ['5']);
  });

  test('waits when it is not known yet who I blocked, but already asks for the posts', () async {
    keepSeen('test.list', posts([1], by: 'bad'));
    final list = Completer<Set<String>>();
    open(blocked: () => list.future);
    await settle();
    expect(app.read(feed).hasValue, isFalse);
    expect(server.asked, hasLength(1));
    list.complete({'bad'});
    server.asked.single.complete(posts([1], by: 'bad'));
    await settle();
    expect(ids(app.read(feed).value!), isEmpty);
  });

  test('without a connection last time stays, and the list says so', () async {
    keepSeen('test.list', posts([1, 2]));
    open();
    server.asked.single.completeError('offline');
    await settle();
    final f = app.read(feed).value!;
    expect(ids(f), ['1', '2']);
    expect(f.offline, isTrue);
    expect(f.count('item', 'items'), contains('No connection'));
  });

  test('without a connection or anything from last time it is an error', () async {
    open();
    server.asked.single.completeError('offline');
    await settle();
    expect(app.read(feed).hasError, isTrue);
  });

  test('a refresh that fails keeps every page that was loaded', () async {
    open();
    server.asked.single.complete(posts(List.generate(feedPage, (i) => i)));
    await settle();
    app.read(feed.notifier).more().ignore();
    server.asked.last.complete(posts([100, 101]));
    await settle();
    expect(app.read(feed).value!.items, hasLength(feedPage + 2));

    app.invalidate(feed);
    await settle();
    server.asked.last.completeError('offline');
    await settle();
    expect(app.read(feed).value!.items, hasLength(feedPage + 2));
    expect(app.read(feed).value!.offline, isTrue);
  });

  test('a refresh does not go back to the older copy first', () async {
    open();
    server.asked.single.complete(posts([1]));
    await settle();
    keepSeen('test.list', posts([9]));
    app.invalidate(feed);
    await settle();
    server.asked.last.complete(posts([2, 1]));
    await settle();
    expect(shown.map(ids), [['1'], ['2', '1']]);
  });

  test('small lists: the same answer again does not reload what depends on it', () async {
    final answers = <Completer<Object?>>[];
    final small = AsyncNotifierProvider<SeenNotifier<Set<String>>, Set<String>>(() => SeenNotifier(
        (ref, first) => first('small', () => (answers..add(Completer())).last.future, (j) => {...(j as List).cast<String>()})));
    var loads = 0;
    final depends = FutureProvider((ref) async {
      await ref.watch(small.future);
      return ++loads;
    });
    keepSeen('small', ['a']);
    app = ProviderContainer(retry: (_, _) => null)..listen(depends, (_, _) {});
    await settle();
    expect(app.read(small).value, {'a'});
    expect(loads, 1);
    answers.single.complete(['a']);
    await settle();
    expect(loads, 1);

    app.invalidate(small);
    await settle();
    answers.last.complete(['a', 'b']);
    await settle();
    expect(app.read(small).value, {'a', 'b'});
    expect(loads, 2);
    expect(seen('small'), ['a', 'b']);
  });

  test('signing out wipes what was mine and nothing else', () {
    app = ProviderContainer();
    keepSeen('my.u1.face', [1]);
    keepSeen('market.fulafia.all', [2]);
    forgetMine();
    expect(seen('my.u1.face'), isNull);
    expect(seen('market.fulafia.all'), [2]);
  });

  test('a half-written or older copy counts as none', () {
    app = ProviderContainer();
    store.write('odd', '[{"id":');
    expect(seen('odd'), isNull);
    keepSeen('older', {'rows': 1});
    expect(seenRows('older', (r) => r), isNull);
  });

  test('phone numbers and messages are never remembered', () {
    app = ProviderContainer();
    final me = Profile(id: 'u1', fullName: 'Ada', phoneNumber: '08030000000', bio: 'x', createdAt: DateTime(2026))..rejectionReason = 'blurry';
    expect('${me.face}', isNot(contains('0803')));
    expect('${me.face}', isNot(contains('blurry')));
    expect(Profile.fromJson(me.face.single).displayName, 'Ada');

    final chat = Conversation(id: 'c', listingId: 'l', listingType: 'housing', participant1: 'u1', participant2: 'u2',
        lastMessageText: 'my number is 0803', lastMessageSenderId: 'u2', lastMessageAt: DateTime(2026, 5), createdAt: DateTime(2026));
    expect('${chat.kept}', isNot(contains('number')));
    final again = Conversation.fromJson(chat.kept);
    expect(again.lastMessageText, ' ');
    expect(again.sortKey, chat.sortKey);
  });
}
