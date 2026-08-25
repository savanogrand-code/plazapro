import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:plaza/core/constants/app_constants.dart';

void main() async {
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    publishableKey: AppConstants.supabaseAnonKey,
  );

  final client = Supabase.instance.client;

  // Let's sign up a dummy user
  final email = 'test_${DateTime.now().millisecondsSinceEpoch}@example.com';

  try {
    print('Signing up...');
    final response = await client.auth.signUp(
      email: email,
      password: 'Password123!',
      data: {'full_name': 'Test User'},
    );

    final userId = response.user!.id;
    print('Sign up successful! User ID: $userId');

    print('Attempting to insert profile...');
    await client.from('profiles').upsert({
      'id': userId,
      'role': 'student',
      'full_name': 'Test User',
    });

    print('Profile inserted successfully!');
  } on PostgrestException catch (e) {
    print('POSTGREST ERROR: ${e.message}');
    print('DETAILS: ${e.details}');
    print('HINT: ${e.hint}');
  } on AuthException catch (e) {
    print('AUTH ERROR: ${e.message}');
  } catch (e) {
    print('UNKNOWN ERROR: $e');
  }
}
