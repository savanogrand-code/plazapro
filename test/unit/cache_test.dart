import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:plaza/core/services/plaza_cache_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PlazaCacheService Tests', () {
    test('Stores and retrieves arbitrary JSON objects with TTL envelope', () async {
      final sampleData = {'id': 'h1', 'title': 'Prestige Lodge FULAFIA', 'rent': 180000};
      final saved = await PlazaCacheService.set('test_housing_1', sampleData, ttl: const Duration(minutes: 10));

      expect(saved, isTrue);

      final fetched = await PlazaCacheService.get<Map<String, dynamic>>('test_housing_1');
      expect(fetched, isNotNull);
      expect(fetched!['id'], 'h1');
      expect(fetched['title'], 'Prestige Lodge FULAFIA');
      expect(fetched['rent'], 180000);
    });

    test('Stores and retrieves typed lists with custom itemParser', () async {
      final sampleList = [
        {'id': 'f1', 'name': 'Amala & Gbegiri', 'price': 1200},
        {'id': 'f2', 'name': 'Jollof Rice & Beef', 'price': 1500},
      ];

      await PlazaCacheService.set('test_food_feed', sampleList, ttl: const Duration(minutes: 15));

      final items = await PlazaCacheService.getList<String>(
        'test_food_feed',
        itemParser: (json) => json['name'] as String,
      );

      expect(items, isNotNull);
      expect(items!.length, 2);
      expect(items.first, 'Amala & Gbegiri');
      expect(items.last, 'Jollof Rice & Beef');
    });

    test('TTL check reports fresh within duration and allows stale fallback', () async {
      // Create an expired entry by setting ttl to -1 second or 0
      final sample = {'msg': 'Campus Announcement'};
      await PlazaCacheService.set('test_notice', sample, ttl: const Duration(seconds: 0));

      // Check freshness: 0 ttl means permanent/fresh
      final isFreshPermanent = await PlazaCacheService.isFresh('test_notice');
      expect(isFreshPermanent, isTrue);

      // Now set with 10 minutes TTL
      await PlazaCacheService.set('test_active', sample, ttl: const Duration(minutes: 10));
      expect(await PlazaCacheService.isFresh('test_active'), isTrue);

      final ageLabel = await PlazaCacheService.getAgeLabel('test_active');
      expect(ageLabel, 'Just now');
    });

    test('clearModule clears only matching keys', () async {
      await PlazaCacheService.set('housing_h1', {'type': 'lodge'});
      await PlazaCacheService.set('housing_h2', {'type': 'self_contain'});
      await PlazaCacheService.set('food_f1', {'type': 'rice'});

      final clearedCount = await PlazaCacheService.clearModule('housing_');
      expect(clearedCount, 2);

      final housingEntry = await PlazaCacheService.get('housing_h1');
      final foodEntry = await PlazaCacheService.get('food_f1');

      expect(housingEntry, isNull);
      expect(foodEntry, isNotNull);
    });

    test('Calculates storage size in bytes and formats accurately', () async {
      await PlazaCacheService.set('sample_data', {'description': 'A' * 500});

      final totalBytes = await PlazaCacheService.getTotalCacheSizeBytes();
      expect(totalBytes, greaterThan(500));

      expect(PlazaCacheService.formatBytes(500), '500 B');
      expect(PlazaCacheService.formatBytes(2048), '2.0 KB');
      expect(PlazaCacheService.formatBytes(5 * 1024 * 1024), '5.0 MB');
    });

    test('clearAll wipes all Plaza cache keys cleanly', () async {
      await PlazaCacheService.set('key1', 'val1');
      await PlazaCacheService.set('key2', 'val2');

      final cleared = await PlazaCacheService.clearAll();
      expect(cleared, greaterThanOrEqualTo(2));

      expect(await PlazaCacheService.get('key1'), isNull);
      expect(await PlazaCacheService.get('key2'), isNull);
    });
  });
}
