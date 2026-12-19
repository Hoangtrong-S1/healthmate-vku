import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/usecases/usecase.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    required GetCurrentProfileUseCase getCurrentProfile,
    required SignInUseCase signIn,
    required SignUpUseCase signUp,
    required ContinueGuestUseCase continueGuest,
    required UpdateProfileUseCase updateProfile,
    required SignOutUseCase signOut,
    void Function(String? userId)? onSessionChanged,
  })  : _getCurrentProfile = getCurrentProfile,
        _signIn = signIn,
        _signUp = signUp,
        _continueGuest = continueGuest,
        _updateProfile = updateProfile,
        _signOut = signOut,
        _onSessionChanged = onSessionChanged,
        super(const AuthInitial());

  final GetCurrentProfileUseCase _getCurrentProfile;
  final SignInUseCase _signIn;
  final SignUpUseCase _signUp;
  final ContinueGuestUseCase _continueGuest;
  final UpdateProfileUseCase _updateProfile;
  final SignOutUseCase _signOut;
  final void Function(String? userId)? _onSessionChanged;

  UserProfile? get currentProfile {
    final s = state;
    if (s is AuthAuthenticated) return s.profile;
    if (s is AuthNeedsOnboarding) return s.profile;
    return null;
  }

  Future<void> checkSession() async {
    emit(const AuthLoading());
    final result = await _getCurrentProfile(const NoParams());
    result.fold(
      (failure) => emit(AuthUnauthenticated(errorMessage: failure.message)),
      (profile) {
        _onSessionChanged?.call(profile?.id);
        if (profile == null) {
          emit(const AuthUnauthenticated());
        } else if (!profile.onboardingCompleted) {
          emit(AuthNeedsOnboarding(profile));
        } else {
          emit(AuthAuthenticated(profile));
        }
      },
    );
  }

  Future<void> signIn(String email, String password) async {
    emit(const AuthLoading());
    final result = await _signIn(SignInParams(email: email, password: password));
    result.fold(
      (failure) => emit(AuthUnauthenticated(errorMessage: failure.message)),
      (profile) {
        _onSessionChanged?.call(profile.id);
        emit(
          profile.onboardingCompleted
              ? AuthAuthenticated(profile)
              : AuthNeedsOnboarding(profile),
        );
      },
    );
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    emit(const AuthLoading());
    final result = await _signUp(
      SignUpParams(email: email, password: password, fullName: fullName),
    );
    result.fold(
      (failure) => emit(AuthUnauthenticated(errorMessage: failure.message)),
      (profile) {
        _onSessionChanged?.call(profile.id);
        emit(AuthNeedsOnboarding(profile));
      },
    );
  }

  Future<void> continueOfflineGuest({String fullName = 'Sinh viên VKU'}) async {
    emit(const AuthLoading());
    final result = await _continueGuest(fullName);
    result.fold(
      (failure) => emit(AuthUnauthenticated(errorMessage: failure.message)),
      (profile) {
        _onSessionChanged?.call(profile.id);
        emit(
          profile.onboardingCompleted
              ? AuthAuthenticated(profile)
              : AuthNeedsOnboarding(profile),
        );
      },
    );
  }

  Future<void> saveProfile(UserProfile updated) async {
    emit(const AuthLoading());
    final result = await _updateProfile(updated);
    result.fold(
      (failure) => emit(AuthUnauthenticated(errorMessage: failure.message)),
      (profile) {
        _onSessionChanged?.call(profile.id);
        emit(
          profile.onboardingCompleted
              ? AuthAuthenticated(profile)
              : AuthNeedsOnboarding(profile),
        );
      },
    );
  }

  Future<void> signOut() async {
    emit(const AuthLoading());
    await _signOut(const NoParams());
    _onSessionChanged?.call(null);
    emit(const AuthUnauthenticated());
  }
}
