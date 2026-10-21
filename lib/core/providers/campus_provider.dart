import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/campus_model.dart';
import '../repositories/campus_repository.dart';

const String _kActiveCampusKey = 'plaza_active_campus_id';

final campusesListProvider = FutureProvider<List<CampusModel>>((ref) async {
  final repo = ref.watch(campusRepositoryProvider);
  return repo.getActiveCampuses();
});

class ActiveCampusNotifier extends StateNotifier<CampusModel> {
  final Ref _ref;

  ActiveCampusNotifier(this._ref) : super(CampusModel.fulafia) {
    _initFromStorage();
  }

  Future<void> _initFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedId = prefs.getString(_kActiveCampusKey);
      if (savedId != null && savedId.isNotEmpty) {
        final repo = _ref.read(campusRepositoryProvider);
        final found = await repo.getCampusById(savedId);
        state = found;
      }
    } catch (_) {}
  }

  Future<void> setCampus(CampusModel campus) async {
    state = campus;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kActiveCampusKey, campus.id);
    } catch (_) {}
  }
}

final activeCampusProvider = StateNotifierProvider<ActiveCampusNotifier, CampusModel>((ref) {
  return ActiveCampusNotifier(ref);
});
