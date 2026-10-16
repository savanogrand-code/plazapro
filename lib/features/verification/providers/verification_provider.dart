import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../auth/providers/auth_provider.dart';
import '../repositories/verification_repository.dart';

class VerificationController extends StateNotifier<AsyncValue<void>> {
  final VerificationRepository _repository;
  final Ref _ref;

  VerificationController(this._repository, this._ref)
      : super(const AsyncValue.data(null));

  Future<void> submitStudentVerification({
    required XFile studentId,
    required XFile selfieWithId,
    required String matricNumber,
  }) async {
    state = const AsyncValue.loading();
    final user = _ref.read(authUserProvider).value;

    if (user == null) {
      state = AsyncValue.error('User not authenticated', StackTrace.current);
      return;
    }

    state = await AsyncValue.guard(() async {
      final studentIdUrl = await _repository.uploadDocument(
        user.id,
        'student_id',
        studentId,
      );
      final selfieUrl = await _repository.uploadDocument(
        user.id,
        'selfie_with_id',
        selfieWithId,
      );
      await _repository.submitVerification(
        userId: user.id,
        studentIdUrl: studentIdUrl,
        selfieWithIdUrl: selfieUrl,
        matricNumber: matricNumber,
      );
      // Refresh user profile
      _ref.invalidate(userProfileProvider);
    });
  }

  Future<void> submitLandlordVerification(
    XFile ninDoc,
    XFile propertyDoc,
  ) async {
    state = const AsyncValue.loading();
    final user = _ref.read(authUserProvider).value;

    if (user == null) {
      state = AsyncValue.error('User not authenticated', StackTrace.current);
      return;
    }

    state = await AsyncValue.guard(() async {
      final ninUrl = await _repository.uploadDocument(user.id, 'nin', ninDoc);
      final propertyUrl = await _repository.uploadDocument(
        user.id,
        'property',
        propertyDoc,
      );

      await _repository.submitVerification(
        userId: user.id,
        ninUrl: ninUrl,
        propertyDocUrl: propertyUrl,
      );
      // Refresh user profile
      _ref.invalidate(userProfileProvider);
    });
  }

  Future<void> submitGuestVerification({
    required XFile ninDoc,
    required XFile selfieWithId,
  }) async {
    state = const AsyncValue.loading();
    final user = _ref.read(authUserProvider).value;

    if (user == null) {
      state = AsyncValue.error('User not authenticated', StackTrace.current);
      return;
    }

    state = await AsyncValue.guard(() async {
      final ninUrl = await _repository.uploadDocument(user.id, 'nin', ninDoc);
      final selfieUrl = await _repository.uploadDocument(
        user.id,
        'selfie_with_id',
        selfieWithId,
      );

      await _repository.submitVerification(
        userId: user.id,
        ninUrl: ninUrl,
        selfieWithIdUrl: selfieUrl,
      );
      // Refresh user profile
      _ref.invalidate(userProfileProvider);
    });
  }
}

final verificationControllerProvider =
    StateNotifierProvider<VerificationController, AsyncValue<void>>((ref) {
  return VerificationController(
    ref.watch(verificationRepositoryProvider),
    ref,
  );
});
