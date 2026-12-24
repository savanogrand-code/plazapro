import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/create/post_style.dart';
import 'package:plaza/features/home/home_posts.dart';

HomePost post(PostKind kind, String id, {bool boosted = false, String? photo = 'https://x/y.jpg'}) =>
    HomePost(kind: kind, id: id, path: '/$id', title: id, price: '', about: '', source: id, photo: photo, boosted: boosted);

void main() {
  final hour = DateTime.fromMillisecondsSinceEpoch(0);
  List<String> ids(List<List<HomePost>> kinds, [int hours = 0]) => [for (final p in stage(kinds, hour.add(Duration(hours: hours)))) p.id];
  List<HomePost> many(PostKind k, String name, int n, {bool boosted = false}) => [for (var i = 1; i <= n; i++) post(k, '$name$i', boosted: boosted)];

  test('boosted posts stand first, then events, then new posts with a photo', () {
    expect(ids([
      [post(PostKind.event, 'e1')],
      [post(PostKind.item, 'bare', photo: null), ...many(PostKind.item, 'i', 3)],
      [post(PostKind.place, 'paid', boosted: true), ...many(PostKind.place, 'l', 3)],
    ]), ['paid', 'e1', 'i1', 'l1', 'i2']);
  });

  test('a boosted post without a photo is there too', () {
    expect(ids([[post(PostKind.service, 's', boosted: true, photo: null)]]), ['s']);
  });

  test('every boosted post leads in its turn', () {
    final kinds = [many(PostKind.item, 'i', 4, boosted: true), many(PostKind.event, 'e', 2, boosted: true)];
    expect(ids(kinds), ['i1', 'e1', 'i2', 'e2', 'i3', 'i4']);
    expect({for (var h = 0; h < 6; h++) ids(kinds, h).first}, hasLength(6));
  });

  test('with more boosted posts than places, all still get on', () {
    final kinds = [many(PostKind.item, 'i', 25, boosted: true)];
    expect(ids(kinds), hasLength(stageMost));
    expect({for (var h = 0; h < 25; h++) ...ids(kinds, h)}, hasLength(25));
  });

  test('nothing posted, nothing shown', () => expect(ids([[], []]), isEmpty));
}
