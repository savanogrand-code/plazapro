import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import '../../sections/sections.dart';
import '../models/event_model.dart';
import '../repositories/event_repository.dart';

final eventCategoryFilterProvider = StateProvider<EventCategory?>((ref) => null);
final eventDateFilterProvider = StateProvider<String>((ref) => 'all'); // 'all', 'this_week', 'upcoming'
final eventSearchQueryProvider = StateProvider<String>((ref) => '');

final eventsFeedProvider = FutureProvider<List<CampusEvent>>((ref) async {
  final repo = ref.watch(eventRepositoryProvider);
  final category = ref.watch(eventCategoryFilterProvider);
  final dateFilter = ref.watch(eventDateFilterProvider);
  final search = ref.watch(eventSearchQueryProvider);
  final activeCampus = ref.watch(activeCampusProvider);

  return repo.getEvents(
    campusId: activeCampus.id,
    category: category,
    dateFilter: dateFilter,
    searchQuery: search,
  );
});

final userTicketsProvider = FutureProvider<List<EventTicket>>((ref) async {
  final user = ref.watch(authUserProvider).value;
  final repo = ref.watch(eventRepositoryProvider);
  return repo.getUserTickets(user?.id ?? 'current-user');
});

final hostedEventsProvider = FutureProvider<List<CampusEvent>>((ref) async {
  final user = ref.watch(authUserProvider).value;
  final repo = ref.watch(eventRepositoryProvider);
  return repo.getHostedEvents(user?.id ?? 'org-student');
});

final eventAttendeesProvider =
    FutureProvider.family<List<EventTicket>, String>((ref, eventId) async {
  final repo = ref.watch(eventRepositoryProvider);
  return repo.getEventAttendees(eventId);
});

class CheckInTicketController extends StateNotifier<AsyncValue<TicketCheckInResult?>> {
  final EventRepository _repo;
  final Ref _ref;

  CheckInTicketController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<bool> checkIn(String ticketCode, String eventId) async {
    final res = await checkInAtomic(ticketCode: ticketCode, eventId: eventId);
    return res.success;
  }

  Future<TicketCheckInResult> checkInAtomic({
    required String ticketCode,
    required String eventId,
    String gateLabel = 'Main Gate',
    String? scannerId,
  }) async {
    state = const AsyncValue.loading();
    try {
      final result = await _repo.checkInTicketAtomic(
        ticketCode: ticketCode,
        eventId: eventId,
        gateLabel: gateLabel,
        scannerId: scannerId,
      );
      _ref.invalidate(eventAttendeesProvider(eventId));
      state = AsyncValue.data(result);
      return result;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return TicketCheckInResult(
        success: false,
        status: 'error',
        message: e.toString(),
      );
    }
  }
}

final checkInTicketControllerProvider =
    StateNotifierProvider<CheckInTicketController, AsyncValue<TicketCheckInResult?>>((ref) {
  return CheckInTicketController(ref.watch(eventRepositoryProvider), ref);
});

class UpdateEventStatusController extends StateNotifier<AsyncValue<void>> {
  final EventRepository _repo;
  final Ref _ref;

  UpdateEventStatusController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<void> updateStatus(String eventId, String newStatus) async {
    state = const AsyncValue.loading();
    try {
      await _repo.updateEventStatus(eventId, newStatus);
      _ref.invalidate(hostedEventsProvider);
      _ref.invalidate(eventsFeedProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final updateEventStatusControllerProvider =
    StateNotifierProvider<UpdateEventStatusController, AsyncValue<void>>((ref) {
  return UpdateEventStatusController(ref.watch(eventRepositoryProvider), ref);
});

class BookTicketController extends StateNotifier<AsyncValue<List<EventTicket>?>> {
  final EventRepository _repo;
  final Ref _ref;

  BookTicketController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<EventTicket?> bookTicket({
    required CampusEvent event,
    required String ticketType,
    required int pricePaid,
  }) async {
    final list = await bookMultipleTickets(
      event: event,
      ticketType: ticketType,
      pricePaid: pricePaid,
      quantity: 1,
    );
    return list.isNotEmpty ? list.first : null;
  }

  Future<List<EventTicket>> bookMultipleTickets({
    required CampusEvent event,
    required String ticketType,
    required int pricePaid,
    int quantity = 1,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = _ref.read(authUserProvider).value;
      final profile = _ref.read(userProfileProvider).value;

      final tickets = await _repo.bookMultipleTickets(
        event: event,
        userId: user?.id ?? 'guest-user',
        userName: profile?.fullName ?? 'Campus Student',
        ticketType: ticketType,
        pricePaid: pricePaid,
        quantity: quantity,
      );

      _ref.invalidate(userTicketsProvider);
      state = AsyncValue.data(tickets);
      return tickets;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return [];
    }
  }
}

final bookTicketControllerProvider =
    StateNotifierProvider<BookTicketController, AsyncValue<List<EventTicket>?>>((ref) {
  return BookTicketController(ref.watch(eventRepositoryProvider), ref);
});

class CreateEventController extends StateNotifier<AsyncValue<void>> {
  final EventRepository _repo;
  final Ref _ref;

  CreateEventController(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<CampusEvent?> createEvent({
    required String title,
    required String description,
    required EventCategory category,
    required String venue,
    required DateTime eventDate,
    required String timeString,
    required String bannerUrl,
    required bool isFree,
    int regularPrice = 0,
    int vipPrice = 0,
    int capacity = 200,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = _ref.read(authUserProvider).value;
      final profile = _ref.read(userProfileProvider).value;
      final activeCampus = _ref.read(activeCampusProvider);

      // The database has the last word: unpaid posts wait, and events that sell tickets are checked by an admin
      final mustPay = (await _ref.read(sectionsProvider.future))['events']?.mustPay ?? false;
      final isPaid = !isFree && (regularPrice > 0 || vipPrice > 0);
      final status = mustPay ? 'awaiting_payment' : isPaid ? 'pending_approval' : 'active';

      final data = <String, dynamic>{
        'campus_id': activeCampus.id,
        'organizer_id': user?.id ?? 'org-student',
        'organizer_name': profile?.fullName ?? 'Student Organizer',
        'organizer_avatar': profile?.avatarUrl,
        'is_organizer_verified': profile?.isVerified ?? true,
        'title': title,
        'description': description,
        'category': category.name,
        'venue': venue,
        'event_date': eventDate.toIso8601String(),
        'time_string': timeString,
        'banner_url': bannerUrl,
        'is_free': isFree,
        'regular_price': regularPrice,
        'vip_price': vipPrice,
        'capacity': capacity,
        'attendees_count': 0,
        'status': status,
      };

      final created = await _repo.createEvent(data);
      _ref.invalidate(eventsFeedProvider);
      _ref.invalidate(hostedEventsProvider);
      state = const AsyncValue.data(null);
      return created;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final createEventControllerProvider =
    StateNotifierProvider<CreateEventController, AsyncValue<void>>((ref) {
  return CreateEventController(ref.watch(eventRepositoryProvider), ref);
});
