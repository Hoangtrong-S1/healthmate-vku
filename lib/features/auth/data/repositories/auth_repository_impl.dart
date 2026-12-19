import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/models/user_profile_model.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required AuthLocalDataSource localDataSource,
    required AuthRemoteDataSource remoteDataSource,
    void Function()? onMutationQueued,
  })  : _local = localDataSource,
        _remote = remoteDataSource,
        _onMutationQueued = onMutationQueued;

  static const String offlineGuestId = kOfflineGuestUserId;

  final AuthLocalDataSource _local;
  final AuthRemoteDataSource _remote;
  final void Function()? _onMutationQueued;

  @override
  Future<Either<Failure, UserProfile?>> getCurrentProfile() async {
    try {
      final userId =
          _remote.currentAuthUserId ?? await _local.getActiveUserId();
      if (userId == null) return const Right(null);

      final localProfile = await _local.getProfile(userId);
      if (localProfile != null) {
        return Right(localProfile);
      }

      if (_remote.isConfigured && userId != offlineGuestId) {
        final remoteProfile = await _remote.fetchProfile(userId);
        if (remoteProfile != null) {
          await _local.saveProfile(remoteProfile);
          await _local.setActiveUserId(remoteProfile.id);
          return Right(remoteProfile);
        }
      }
      return const Right(null);
    } catch (e) {
      return Left(AuthFailure('Không thể kiểm tra phiên đăng nhập: $e'));
    }
  }

  @override
  Future<Either<Failure, UserProfile>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      if (!_remote.isConfigured) {
        return const Left(
          AuthFailure(
            'Supabase chưa được cấu hình trong .env. Hãy dùng "Chế độ Offline" để trải nghiệm ngay.',
          ),
        );
      }
      final profile = await _remote.signInWithEmail(email, password);
      await _local.saveProfile(profile);
      await _local.setActiveUserId(profile.id);
      return Right(profile);
    } catch (e) {
      return Left(AuthFailure('Đăng nhập thất bại: $e'));
    }
  }

  @override
  Future<Either<Failure, UserProfile>> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
  }) async {
    try {
      if (!_remote.isConfigured) {
        return const Left(
          AuthFailure(
            'Supabase chưa được cấu hình trong .env. Hãy dùng "Chế độ Offline" để trải nghiệm ngay.',
          ),
        );
      }
      final profile = await _remote.signUpWithEmail(email, password, fullName);
      await _local.saveProfile(profile);
      await _local.setActiveUserId(profile.id);
      return Right(profile);
    } catch (e) {
      return Left(AuthFailure('Đăng ký thất bại: $e'));
    }
  }

  @override
  Future<Either<Failure, UserProfile>> continueOfflineGuest({
    String fullName = 'Sinh viên VKU',
  }) async {
    try {
      final existing = await _local.getProfile(offlineGuestId);
      if (existing != null) {
        await _local.setActiveUserId(existing.id);
        return Right(existing);
      }

      final guest = UserProfileModel(
        id: offlineGuestId,
        email: 'offline@healthmate.vku.udn.vn',
        fullName: fullName,
        heightCm: 170,
        weightKg: 65,
        targetWeightKg: 63,
        dailyWaterGoalMl: 2250,
        dailyCalorieGoal: 1950,
        dailySleepGoalHours: 7.5,
        onboardingCompleted: false,
        updatedAt: DateTime.now(),
      );
      await _local.saveProfile(guest);
      await _local.setActiveUserId(guest.id);
      return Right(guest);
    } catch (e) {
      return Left(DatabaseFailure('Không thể tạo hồ sơ cục bộ: $e'));
    }
  }

  @override
  Future<Either<Failure, UserProfile>> updateProfile(
    UserProfile profile,
  ) async {
    try {
      final model = UserProfileModel.fromEntity(
        profile.copyWith(updatedAt: DateTime.now()),
      );
      await _local.saveProfile(model);
      if (_remote.isConfigured && model.id != offlineGuestId) {
        try {
          await _remote.upsertProfile(model);
        } catch (_) {
          // Local update succeeded; enqueue for OfflineSyncEngine retry when online.
          await _local.enqueueProfileSync(model);
          _onMutationQueued?.call();
        }
      }
      return Right(model);
    } catch (e) {
      return Left(DatabaseFailure('Không thể cập nhật hồ sơ: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> signOut() async {
    try {
      await _remote.signOut();
      await _local.setActiveUserId(null);
      return const Right(unit);
    } catch (e) {
      return Left(AuthFailure('Đăng xuất thất bại: $e'));
    }
  }
}
