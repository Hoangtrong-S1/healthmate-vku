import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.errorMessage});

  final String? errorMessage;

  @override
  List<Object?> get props => [errorMessage];
}

class AuthNeedsOnboarding extends AuthState {
  const AuthNeedsOnboarding(this.profile);

  final UserProfile profile;

  @override
  List<Object?> get props => [profile];
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.profile);

  final UserProfile profile;

  @override
  List<Object?> get props => [profile];
}
