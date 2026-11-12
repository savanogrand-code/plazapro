import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import '../models/roommate_model.dart';
import '../repositories/roommate_repository.dart';

class RoommateFilterState {
  final bool? hasRoom; // null = all, true = has room, false = needs room
  final String gender; // 'All', 'Male', 'Female'
  final String level; // 'All', '100 Level', '200 Level', '300 Level', '400 Level', '500 Level', 'Postgraduate'
  final String moveInTimeline; // 'All', 'Immediate', 'Within 1 Month', 'Next Semester', 'Flexible'
  final String searchQuery;
  final int? maxBudget;

  const RoommateFilterState({
    this.hasRoom,
    this.gender = 'All',
    this.level = 'All',
    this.moveInTimeline = 'All',
    this.searchQuery = '',
    this.maxBudget,
  });

  RoommateFilterState copyWith({
    bool? hasRoom,
    bool clearHasRoom = false,
    String? gender,
    String? level,
    String? moveInTimeline,
    String? searchQuery,
    int? maxBudget,
    bool clearMaxBudget = false,
  }) {
    return RoommateFilterState(
      hasRoom: clearHasRoom ? null : (hasRoom ?? this.hasRoom),
      gender: gender ?? this.gender,
      level: level ?? this.level,
      moveInTimeline: moveInTimeline ?? this.moveInTimeline,
      searchQuery: searchQuery ?? this.searchQuery,
      maxBudget: clearMaxBudget ? null : (maxBudget ?? this.maxBudget),
    );
  }
}

final roommateFilterProvider = StateProvider<RoommateFilterState>((ref) {
  return const RoommateFilterState();
});

final roommateFeedProvider = FutureProvider<List<RoommateRequest>>((ref) async {
  final repo = ref.watch(roommateRepositoryProvider);
  final filter = ref.watch(roommateFilterProvider);
  final activeCampus = ref.watch(activeCampusProvider);

  final list = await repo.getRoommateRequests(
    campusId: activeCampus.id,
    hasRoom: filter.hasRoom,
    gender: filter.gender,
    level: filter.level,
    location: filter.searchQuery,
    maxBudget: filter.maxBudget,
  );

  return list;
});

final myRoommatesProvider = FutureProvider<List<RoommateRequest>>((ref) async {
  final user = ref.watch(authUserProvider).value;
  final repo = ref.watch(roommateRepositoryProvider);
  return repo.getMyRoommateRequests(user?.id ?? 'guest-user');
});

class UpdateRoommateStatusController extends StateNotifier<AsyncValue<void>> {
  final RoommateRepository _repo;
  final Ref _ref;

  UpdateRoommateStatusController(this._repo, this._ref)
      : super(const AsyncValue.data(null));

  Future<void> updateStatus(String id, String status) async {
    state = const AsyncValue.loading();
    try {
      await _repo.updateRoommateStatus(id, status);
      _ref.invalidate(myRoommatesProvider);
      _ref.invalidate(roommateFeedProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final updateRoommateStatusControllerProvider =
    StateNotifierProvider<UpdateRoommateStatusController, AsyncValue<void>>((ref) {
  return UpdateRoommateStatusController(ref.watch(roommateRepositoryProvider), ref);
});

class DeleteRoommateRequestController extends StateNotifier<AsyncValue<void>> {
  final RoommateRepository _repo;
  final Ref _ref;

  DeleteRoommateRequestController(this._repo, this._ref)
      : super(const AsyncValue.data(null));

  Future<void> deleteRequest(String id) async {
    state = const AsyncValue.loading();
    try {
      await _repo.deleteRoommateRequest(id);
      _ref.invalidate(myRoommatesProvider);
      _ref.invalidate(roommateFeedProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final deleteRoommateRequestControllerProvider =
    StateNotifierProvider<DeleteRoommateRequestController, AsyncValue<void>>((ref) {
  return DeleteRoommateRequestController(ref.watch(roommateRepositoryProvider), ref);
});

// Current user's habits for calculating compatibility
class UserHabitsNotifier extends StateNotifier<RoommateHabits> {
  final RoommateRepository _repo;
  final Ref _ref;

  UserHabitsNotifier(this._repo, this._ref)
      : super(const RoommateHabits(
          sleep: 'night_owl',
          cleanliness: 'neat',
          studyNoise: 'music_ok',
          visitors: 'weekends_only',
          cooking: 'cook_together',
          lifestyle: 'non_smoker',
          genderPref: 'any',
        ));

  Future<void> saveHabits(RoommateHabits habits) async {
    state = habits;
    final user = _ref.read(authUserProvider).value;
    if (user != null) {
      try {
        await _repo.saveUserLifestyleHabits(user.id, habits);
      } catch (_) {}
    }
    _ref.invalidate(roommateFeedProvider);
  }
}

final currentUserHabitsProvider =
    StateNotifierProvider<UserHabitsNotifier, RoommateHabits>((ref) {
  return UserHabitsNotifier(ref.watch(roommateRepositoryProvider), ref);
});

final userHandshakesProvider = FutureProvider<List<RoommateHandshake>>((ref) async {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return [];
  final repo = ref.watch(roommateRepositoryProvider);
  return repo.getHandshakesForUser(user.id);
});

class HandshakeController extends StateNotifier<AsyncValue<void>> {
  final RoommateRepository _repo;
  final Ref _ref;

  HandshakeController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<bool> sendHandshake({
    required String requestId,
    required String receiverId,
    required int compatibilityScore,
    required List<String> sharedHighlights,
    String? introNote,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = _ref.read(authUserProvider).value;
      if (user == null) return false;

      await _repo.sendHandshakeRequest(
        requestId: requestId,
        senderId: user.id,
        receiverId: receiverId,
        compatibilityScore: compatibilityScore,
        sharedHighlights: sharedHighlights,
        introNote: introNote,
      );

      _ref.invalidate(userHandshakesProvider);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> updateStatus({
    required String handshakeId,
    required String status,
    String? chatThreadId,
  }) async {
    state = const AsyncValue.loading();
    try {
      await _repo.updateHandshakeStatus(
        handshakeId: handshakeId,
        status: status,
        chatThreadId: chatThreadId,
      );
      _ref.invalidate(userHandshakesProvider);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final handshakeControllerProvider =
    StateNotifierProvider<HandshakeController, AsyncValue<void>>((ref) {
  return HandshakeController(ref.watch(roommateRepositoryProvider), ref);
});

class CreateRoommateController extends StateNotifier<AsyncValue<void>> {
  final RoommateRepository _repo;
  final Ref _ref;

  CreateRoommateController(this._repo, this._ref)
      : super(const AsyncValue.data(null));

  Future<RoommateRequest?> submitRequest({
    required bool hasRoom,
    required String roomType,
    required String preferredLocation,
    required int budgetMax,
    required int rentSplit,
    required String moveInTimeline,
    required String gender,
    required RoommateHabits habits,
    required String bioNote,
    List<String> photos = const [],
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = _ref.read(authUserProvider).value;
      final profile = _ref.read(userProfileProvider).value;
      final activeCampus = _ref.read(activeCampusProvider);

      final data = <String, dynamic>{
        'user_id': user?.id ?? 'guest-user',
        'campus_id': activeCampus.id,
        'user_name': profile?.fullName ?? 'Campus Student',
        'user_avatar': profile?.avatarUrl,
        'gender': gender,
        'faculty': profile?.faculty ?? 'Science',
        'department': profile?.department ?? 'Computer Science',
        'level': profile?.level ?? '300 Level',
        'has_room': hasRoom,
        'room_type': roomType,
        'preferred_location': preferredLocation,
        'budget_max': budgetMax,
        'rent_split': rentSplit,
        'move_in_timeline': moveInTimeline,
        'habits': habits.toJson(),
        'bio_note': bioNote,
        'photos': photos,
        'is_verified': profile?.isVerified ?? false,
        'status': 'active',
      };

      final created = await _repo.createRoommateRequest(data);
      _ref.invalidate(roommateFeedProvider);
      _ref.invalidate(myRoommatesProvider);
      state = const AsyncValue.data(null);
      return created;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final createRoommateControllerProvider =
    StateNotifierProvider<CreateRoommateController, AsyncValue<void>>((ref) {
  return CreateRoommateController(ref.watch(roommateRepositoryProvider), ref);
});
