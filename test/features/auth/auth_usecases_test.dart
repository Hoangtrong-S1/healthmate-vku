import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/domain/services/onboarding_validator.dart';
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

  group('OnboardingValidator', () {
    test('rejects empty / too short / too long display names', () {
      expect(OnboardingValidator.validateName(''), isNotNull);
      expect(OnboardingValidator.validateName('  A  '), isNotNull);
      expect(OnboardingValidator.validateName('A' * 41), isNotNull);
      expect(OnboardingValidator.validateName('Tùng VKU'), isNull);
    });

    test('rejects out-of-range height and weight', () {
      expect(OnboardingValidator.validateHeight(129.9), isNotNull);
      expect(OnboardingValidator.validateHeight(210.1), isNotNull);
      expect(OnboardingValidator.validateHeight(double.nan), isNotNull);
      expect(OnboardingValidator.validateHeight(170), isNull);

      expect(OnboardingValidator.validateWeight(34.9), isNotNull);
      expect(OnboardingValidator.validateWeight(140.1), isNotNull);
      expect(OnboardingValidator.validateWeight(65), isNull);
    });

    test('rejects target weight that would be underweight (BMI < 18.5)', () {
      // 170 cm -> BMI 18.5 tương ứng 53.465 kg -> làm tròn lên 53.5 kg.
      expect(OnboardingValidator.minHealthyTargetKg(170), 53.5);
      final error = OnboardingValidator.validateTargetWeight(
        targetWeightKg: 50,
        heightCm: 170,
      );
      expect(error, contains('BMI 17.3'));
      expect(error, contains('53.5 kg'));
      expect(
        OnboardingValidator.validateTargetWeight(
          targetWeightKg: 53.5,
          heightCm: 170,
        ),
        isNull,
      );
      expect(
        OnboardingValidator.validateTargetWeight(
          targetWeightKg: 150,
          heightCm: 170,
        ),
        isNotNull,
      );
    });

    test('BMI used in onboarding matches UserProfile.bmi', () {
      final bmi = OnboardingValidator.bmiOf(weightKg: 65, heightCm: 170);
      expect(bmi, closeTo(22.49, 0.01));
      final profile = UserProfile(
        id: 'u',
        email: 'e@vku.udn.vn',
        fullName: 'A B',
        heightCm: 170,
        weightKg: 65,
        targetWeightKg: 63,
        dailyWaterGoalMl: 2200,
        dailyCalorieGoal: 2000,
        dailySleepGoalHours: 7.5,
        onboardingCompleted: false,
        updatedAt: DateTime(2026),
      );
      expect(bmi, profile.bmi);
      expect(
        OnboardingValidator.validateBodyStep(
          heightCm: 170,
          weightKg: 65,
          targetWeightKg: 63,
        ),
        isNull,
      );
    });
  });
}
