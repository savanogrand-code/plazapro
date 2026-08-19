import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/collection_model.dart';

final userCollectionsProvider = FutureProvider<List<SavedCollection>>((ref) async {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return [];

  final supabase = Supabase.instance.client;
  final response = await supabase
      .from('collections')
      .select()
      .eq('user_id', user.id)
      .order('created_at', ascending: false);

  return (response as List).map((json) => SavedCollection.fromJson(json)).toList();
});

class CollectionController extends StateNotifier<AsyncValue<void>> {
  CollectionController(this._ref) : super(const AsyncValue.data(null));

  final Ref _ref;
  final _supabase = Supabase.instance.client;

  Future<SavedCollection?> createCollection(String name, {int colorIndex = 0, String iconName = 'folder'}) async {
    final user = _ref.read(authUserProvider).value;
    if (user == null) return null;

    state = const AsyncValue.loading();
    try {
      final response = await _supabase.from('collections').insert({
        'user_id': user.id,
        'name': name,
        'color_index': colorIndex,
        'icon_name': iconName,
      }).select().single();

      _ref.invalidate(userCollectionsProvider);
      state = const AsyncValue.data(null);
      return SavedCollection.fromJson(response);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  Future<void> updateCollection(String id, String name, {int? colorIndex}) async {
    state = const AsyncValue.loading();
    try {
      final updateData = <String, dynamic>{'name': name};
      if (colorIndex != null) updateData['color_index'] = colorIndex;
      await _supabase.from('collections').update(updateData).eq('id', id);
      _ref.invalidate(userCollectionsProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> deleteCollection(String id) async {
    state = const AsyncValue.loading();
    try {
      await _supabase.from('collections').delete().eq('id', id);
      _ref.invalidate(userCollectionsProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final collectionControllerProvider = StateNotifierProvider<CollectionController, AsyncValue<void>>((ref) {
  return CollectionController(ref);
});
