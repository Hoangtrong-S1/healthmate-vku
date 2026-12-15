import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late AuthRepositoryImpl repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    db = await AppDatabase.inMemory(factory: databaseFactoryFfi);
    repository = AuthRepositoryImpl(
      localDataSource: AuthLocalDataSourceImpl(database: db, prefs: prefs),
      remoteDataSource: const AuthRemoteDataSourceImpl(null),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('UserProfile calculates BMI and recommended goals accurately', () {
    final profile = UserProfile(
      id: 'u1',
      email: 'student@vku.udn.vn',
      fullName: 'Sinh vien VKU',
      heightCm: 170,
      weightKg: 65,
      targetWeightKg: 62,
      dailyWaterGoalMl: 2250,
      dailyCalorieGoal: 1800,
      dailySleepGoalHours: 7.5,
      onboardingCompleted: true,
      updatedAt: DateTime(2026, 12, 15),
    );

    expect(profile.bmi, closeTo(22.49, 0.05));
    expect(profile.bmiCategory, 'Bình thường');
    expect(UserProfile.recommendedWaterMl(65), 2300);
    expect(UserProfile.recommendedCalories(65, 62), 1650);
  });

  test('SignInUseCase rejects invalid email or short password', () async {
    final useCase = SignInUseCase(repository);
    final res = await useCase(
      const SignInParams(email: 'invalid-email', password: '123'),
    );
    expect(res.isLeft(), isTrue);
  });

  test('Offline guest flow persists profile and onboarding update in SQLite',
      () async {
    final guestRes = await ContinueGuestUseCase(repository)('An VKU');
    expect(guestRes.isRight(), isTrue);
    final guest = guestRes.getOrElse(() => throw StateError('expected guest'));
    expect(guest.onboardingCompleted, isFalse);

    final updated = guest.copyWith(
      heightCm: 175,
      weightKg: 70,
      onboardingCompleted: true,
    );
    final saveRes = await UpdateProfileUseCase(repository)(updated);
    expect(saveRes.isRight(), isTrue);

    final reloaded = await repository.getCurrentProfile();
    expect(reloaded.isRight(), isTrue);
    final loadedProfile = reloaded.getOrElse(() => null);
    expect(loadedProfile?.onboardingCompleted, isTrue);
    expect(loadedProfile?.heightCm, 175);
  });
}
