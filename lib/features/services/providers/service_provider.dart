import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../../sections/sections.dart';
import '../models/service_model.dart';
import '../repositories/service_repository.dart';

class ServiceFilterState {
  final ServiceCategory? category;
  final String deliveryType; // 'all', 'hostel_visit', 'walk_in', 'remote'
  final String searchQuery;
  final int? maxPrice;

  const ServiceFilterState({
    this.category,
    this.deliveryType = 'all',
    this.searchQuery = '',
    this.maxPrice,
  });

  ServiceFilterState copyWith({
    ServiceCategory? category,
    bool clearCategory = false,
    String? deliveryType,
    String? searchQuery,
    int? maxPrice,
  }) {
    return ServiceFilterState(
      category: clearCategory ? null : (category ?? this.category),
      deliveryType: deliveryType ?? this.deliveryType,
      searchQuery: searchQuery ?? this.searchQuery,
      maxPrice: maxPrice ?? this.maxPrice,
    );
  }
}

final serviceFilterProvider = StateProvider<ServiceFilterState>((ref) {
  return const ServiceFilterState();
});

final servicesFeedProvider = FutureProvider<List<CampusService>>((ref) async {
  final repo = ref.watch(serviceRepositoryProvider);
  final filter = ref.watch(serviceFilterProvider);

  return repo.getServices(
    category: filter.category,
    deliveryType: filter.deliveryType,
    searchQuery: filter.searchQuery,
    maxPrice: filter.maxPrice,
  );
});

final myServicesProvider = FutureProvider<List<CampusService>>((ref) async {
  final user = ref.watch(authUserProvider).value;
  final repo = ref.watch(serviceRepositoryProvider);
  return repo.getMyServices(user?.id ?? 'usr-barber-1');
});

class CreateServiceController extends StateNotifier<AsyncValue<void>> {
  final ServiceRepository _repo;
  final Ref _ref;

  CreateServiceController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<CampusService?> createService({
    required String title,
    required String description,
    required ServiceCategory category,
    required int startingPrice,
    required List<ServicePackageTier> packages,
    required String location,
    required String deliveryType,
    required List<String> portfolioPhotos,
    required String phone,
    required String whatsapp,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = _ref.read(authUserProvider).value;
      final profile = _ref.read(userProfileProvider).value;

      final mustPay = (await _ref.read(sectionsProvider.future))['services']?.mustPay ?? false;
      final data = <String, dynamic>{
        'provider_id': user?.id ?? 'usr-student',
        'provider_name': profile?.fullName ?? 'Student Specialist',
        'provider_avatar': profile?.avatarUrl,
        'is_provider_verified': profile?.isVerified ?? true,
        'faculty': profile?.faculty ?? 'Science',
        'department': profile?.department ?? 'Computer Science',
        'title': title,
        'description': description,
        'category': category.name,
        'starting_price': startingPrice,
        'packages': packages.map((e) => e.toJson()).toList(),
        'location': location,
        'delivery_type': deliveryType,
        'portfolio_photos': portfolioPhotos,
        'phone': phone,
        'whatsapp': whatsapp,
        'rating': 5.0,
        'review_count': 0,
        'status': mustPay ? 'awaiting_payment' : 'active',
      };

      final created = await _repo.createService(data);
      _ref.invalidate(servicesFeedProvider);
      _ref.invalidate(myServicesProvider);
      state = const AsyncValue.data(null);
      return created;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final createServiceControllerProvider =
    StateNotifierProvider<CreateServiceController, AsyncValue<void>>((ref) {
  return CreateServiceController(ref.watch(serviceRepositoryProvider), ref);
});

class DeleteServiceController extends StateNotifier<AsyncValue<void>> {
  final ServiceRepository _repo;
  final Ref _ref;

  DeleteServiceController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<void> deleteService(String id) async {
    state = const AsyncValue.loading();
    try {
      await _repo.deleteService(id);
      _ref.invalidate(servicesFeedProvider);
      _ref.invalidate(myServicesProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final deleteServiceControllerProvider =
    StateNotifierProvider<DeleteServiceController, AsyncValue<void>>((ref) {
  return DeleteServiceController(ref.watch(serviceRepositoryProvider), ref);
});
