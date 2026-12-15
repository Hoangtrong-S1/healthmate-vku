import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/core/usecases/usecase.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/domain/repositories/auth_repository.dart';

class GetCurrentProfileUseCase implements UseCase<UserProfile?, NoParams> {
  const GetCurrentProfileUseCase(this._repository);
  final AuthRepository _repository;

  @override
  Future<Either<Failure, UserProfile?>> call(NoParams params) =>
      _repository.getCurrentProfile();
}

class SignInParams extends Equatable {
  const SignInParams({required this.email, required this.password});
  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

class SignInUseCase implements UseCase<UserProfile, SignInParams> {
  const SignInUseCase(this._repository);
  final AuthRepository _repository;

  @override
  Future<Either<Failure, UserProfile>> call(SignInParams params) {
    final email = params.email.trim();
    if (!email.contains('@') || params.password.length < 6) {
      return Future.value(
        const Left(ValidationFailure('Email không hợp lệ hoặc mật khẩu < 6 ký tự.')),
      );
    }
    return _repository.signInWithEmail(email: email, password: params.password);
  }
}

class SignUpParams extends Equatable {
  const SignUpParams({
    required this.email,
    required this.password,
    required this.fullName,
  });

  final String email;
  final String password;
  final String fullName;

  @override
  List<Object?> get props => [email, password, fullName];
}

class SignUpUseCase implements UseCase<UserProfile, SignUpParams> {
  const SignUpUseCase(this._repository);
  final AuthRepository _repository;

  @override
  Future<Either<Failure, UserProfile>> call(SignUpParams params) {
    final email = params.email.trim();
    final name = params.fullName.trim();
    if (name.length < 2) {
      return Future.value(
        const Left(ValidationFailure('Họ tên cần tối thiểu 2 ký tự.')),
      );
    }
    if (!email.contains('@') || params.password.length < 6) {
      return Future.value(
        const Left(ValidationFailure('Email không hợp lệ hoặc mật khẩu < 6 ký tự.')),
      );
    }
    return _repository.signUpWithEmail(
      email: email,
      password: params.password,
      fullName: name,
    );
  }
}

class ContinueGuestUseCase implements UseCase<UserProfile, String> {
  const ContinueGuestUseCase(this._repository);
  final AuthRepository _repository;

  @override
  Future<Either<Failure, UserProfile>> call(String fullName) =>
      _repository.continueOfflineGuest(fullName: fullName);
}

class UpdateProfileUseCase implements UseCase<UserProfile, UserProfile> {
  const UpdateProfileUseCase(this._repository);
  final AuthRepository _repository;

  @override
  Future<Either<Failure, UserProfile>> call(UserProfile profile) =>
      _repository.updateProfile(profile);
}

class SignOutUseCase implements UseCase<Unit, NoParams> {
  const SignOutUseCase(this._repository);
  final AuthRepository _repository;

  @override
  Future<Either<Failure, Unit>> call(NoParams params) => _repository.signOut();
}
