import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';

abstract class AuthRepository {
  Future<Either<Failure, UserProfile?>> getCurrentProfile();

  Future<Either<Failure, UserProfile>> signInWithEmail({
    required String email,
    required String password,
  });

  Future<Either<Failure, UserProfile>> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
  });

  Future<Either<Failure, UserProfile>> continueOfflineGuest({
    String fullName = 'Sinh viên VKU',
  });

  Future<Either<Failure, UserProfile>> updateProfile(UserProfile profile);

  Future<Either<Failure, Unit>> signOut();
}
