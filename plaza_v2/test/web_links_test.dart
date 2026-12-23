import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/campus.dart';
import 'package:plaza/core/router/web_links.dart';
import 'package:plaza/core/utils/format.dart';

void main() {
  test('links from the first version open the matching page', () {
    expect(legacyRoute('/marketplace'), '/market');
    expect(legacyRoute('/item/abc'), '/market/abc');
    expect(legacyRoute('/listing/abc'), '/housing/abc');
    expect(legacyRoute('/chat/abc'), '/chats/abc');
    expect(legacyRoute('/signin'), '/sign-in');
    expect(legacyRoute('/material/abc'), '/study/abc');
    expect(legacyRoute('/kitchen/abc'), '/food/abc');
    expect(legacyRoute('/academics/downloads'), '/study/saved');
    expect(legacyRoute('/study/new'), isNull);
    expect(legacyRoute('/market/abc'), isNull);
    expect(legacyRoute('/housing'), isNull);
  });

  test('app-only pages', () {
    for (final p in ['/events', '/events/1', '/events/new', '/tickets', '/services', '/food/mine', '/study/1']) {
      expect(isAppOnly(p), isTrue, reason: p);
    }
    for (final p in ['/', '/market', '/roommates', '/roommates/new', '/create/item', '/create/housing', '/market/1/edit', '/chats/1', '/verification']) {
      expect(isAppOnly(p), isFalse, reason: p);
    }
  });

  test('sign-in returns only to pages inside Plaza', () {
    expect(returnPath(Uri.parse(withReturn('/sign-in', '/market/1?q=a b'))), '/market/1?q=a b');
    expect(returnPath(Uri.parse('/sign-in?from=https://evil.example')), '/');
    expect(returnPath(Uri.parse('/sign-in?from=//evil.example')), '/');
    expect(returnPath(Uri.parse('/sign-in')), '/');
  });

  test('distance from campus', () {
    expect(distanceFromCampus(8.506, 8.5227, firstCampus), '0 m from campus');
    expect(distanceFromCampus(8.526, 8.5227, firstCampus), '2.2 km from campus');
  });
}
