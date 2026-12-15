import 'package:healthmate_vku/features/auth/data/models/user_profile_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class AuthRemoteDataSource {
  bool get isConfigured;
  String? get currentAuthUserId;
  Future<UserProfileModel> signInWithEmail(String email, String password);
  Future<UserProfileModel> signUpWithEmail(
    String email,
    String password,
    String fullName,
  );
  Future<UserProfileModel?> fetchProfile(String userId);
  Future<void> upsertProfile(UserProfileModel profile);
  Future<void> signOut();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  const AuthRemoteDataSourceImpl(this._client);

  final SupabaseClient? _client;

  @override
  bool get isConfigured => _client != null;

  @override
  String? get currentAuthUserId => _client?.auth.currentUser?.id;

  @override
  Future<UserProfileModel> signInWithEmail(
    String email,
    String password,
  ) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase chưa được cấu hình trong .env');
    }
    final res = await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final user = res.user;
    if (user == null) {
      throw const AuthException('Không nhận được thông tin phiên đăng nhập.');
    }
    final existing = await fetchProfile(user.id);
    if (existing != null) return existing;

    final fresh = UserProfileModel(
      id: user.id,
      email: user.email ?? email,
      fullName: (user.userMetadata?['full_name'] as String?) ??
          email.split('@').first,
      heightCm: 170,
      weightKg: 65,
      targetWeightKg: 63,
      dailyWaterGoalMl: 2200,
      dailyCalorieGoal: 2000,
      dailySleepGoalHours: 7.5,
      onboardingCompleted: false,
      updatedAt: DateTime.now(),
    );
    await upsertProfile(fresh);
    return fresh;
  }

  @override
  Future<UserProfileModel> signUpWithEmail(
    String email,
    String password,
    String fullName,
  ) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase chưa được cấu hình trong .env');
    }
    final res = await client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
    );
    final user = res.user;
    if (user == null) {
      throw const AuthException('Đăng ký không thành công.');
    }
    final profile = UserProfileModel(
      id: user.id,
      email: user.email ?? email,
      fullName: fullName,
      heightCm: 170,
      weightKg: 65,
      targetWeightKg: 63,
      dailyWaterGoalMl: 2200,
      dailyCalorieGoal: 2000,
      dailySleepGoalHours: 7.5,
      onboardingCompleted: false,
      updatedAt: DateTime.now(),
    );
    if (res.session != null) {
      await upsertProfile(profile);
    }
    return profile;
  }

  @override
  Future<UserProfileModel?> fetchProfile(String userId) async {
    final client = _client;
    if (client == null) return null;
    final data = await client
        .from('user_profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (data == null) return null;
    return UserProfileModel.fromSupabaseMap(data);
  }

  @override
  Future<void> upsertProfile(UserProfileModel profile) async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) return;
    await client.from('user_profiles').upsert(profile.toSupabaseMap());
  }

  @override
  Future<void> signOut() async {
    await _client?.auth.signOut();
  }
}
