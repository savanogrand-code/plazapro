import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plaza/core/providers.dart';
import 'package:plaza/core/seen_io.dart' as store;
import 'package:plaza/features/housing/housing_screens.dart';
import 'package:plaza/features/marketplace/market_screens.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('opening Plaza asks for each list once', () async {
    store.useFolder(Directory.systemTemp.createTempSync('seen'));
    final asked = <String>[];
    final db = SupabaseClient('https://db.invalid', 'key', authOptions: const AuthClientOptions(autoRefreshToken: false), httpClient: MockClient((r) async {
      asked.add(r.url.pathSegments.last);
      return http.Response('[]', 200, headers: {'content-type': 'application/json'}, request: r);
    }));
    final app = ProviderContainer(overrides: [supabaseProvider.overrideWithValue(db)]);
    addTearDown(app.dispose);
    app.listen(currentUserIdProvider, (_, _) {});
    app.listen(housingFeedProvider(allHousing), (_, _) {});
    app.listen(marketFeedProvider(allMarket), (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(asked..sort(), ['listings', 'marketplace_listings']);
  });
}
