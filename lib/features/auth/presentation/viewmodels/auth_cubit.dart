import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../../core/location/user_location_service.dart';
import '../../../../core/notifications/firebase_push_service.dart';
import '../../../treatment/data/patient_clinical_api.dart';
import '../../domain/models/user_model.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository? repository;
  Timer? _countdownTimer;

  /// The application composition root supplies the API-backed repository.
  AuthCubit({this.repository}) : super(const AuthState());

  bool _handleAuthVerificationResult(
    AuthVerification result, {
    required String login,
    String? socialProvider,
    String? socialEmail,
    String? socialName,
  }) {
    if (result.requiresPhoneVerification) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          requiresPhoneVerification: true,
          tempToken: result.tempToken,
          socialEmail: result.socialEmail,
          socialName: result.socialName,
          socialProvider: result.socialProvider,
          clearError: true,
        ),
      );
      return false;
    }

    _countdownTimer?.cancel();
    emit(
      AuthState(
        status: result.isRegistered && result.user != null
            ? AuthStatus.authenticated
            : AuthStatus.profileRequired,
        user: result.user,
        sessionToken: result.token,
        isRegistered: result.isRegistered && result.user != null,
        isAdmin: result.isAdmin,
        phoneNumber: login,
        hasCompletedAssessment: result.hasCompletedAssessment,
        nextStep: result.nextStep,
        latestAssessment: result.latestAssessment,
        socialProvider: socialProvider ?? state.socialProvider,
        socialEmail: socialEmail ?? state.socialEmail,
        socialName: socialName ?? state.socialName,
      ),
    );
    if (result.token.isNotEmpty) {
      unawaited(
        FirebasePushService.syncDeviceTokenWithBackend(
          accessToken: result.token,
        ).then<void>((_) {}),
      );
    }
    if (result.isRegistered && result.user != null) {
      final profileCity = result.user!.city?.trim() ?? '';
      if (profileCity.isNotEmpty) {
        UserLocationService.instance.hydrateFromProfile(city: profileCity);
      } else if (UserLocationService.instance.city.isNotEmpty) {
        unawaited(syncDetectedCity(UserLocationService.instance.city));
      }
    }
    return true;
  }

  Future<void> restoreSession() async {
    final repo = repository;
    if (repo == null) {
      checkAuthStatus();
      return;
    }

    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final restored = await repo.restoreSession();
      if (restored == null) {
        emit(const AuthState(status: AuthStatus.unauthenticated));
        return;
      }
      _handleAuthVerificationResult(restored, login: restored.login);
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(error, 'Could not restore your session.'),
        ),
      );
    }
  }

  void checkAuthStatus() {
    if (state.status != AuthStatus.initial) return;
    if (repository == null) {
      emit(state.copyWith(status: AuthStatus.unauthenticated));
    } else {
      unawaited(restoreSession());
    }
  }

  Future<bool> sendOtp(String login) async {
    final normalizedLogin = login.trim();
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      await repo.requestOtp(normalizedLogin);

      _startCountdownTimer();
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          isOtpSent: true,
          phoneNumber: normalizedLogin,
          resendCountdown: 60,
          clearError: true,
        ),
      );
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          isOtpSent: false,
          errorMessage: _message(
            error,
            'Could not send the verification code.',
          ),
        ),
      );
      return false;
    }
  }

  Future<bool> resendOtp() async {
    final login = state.phoneNumber;
    if (state.resendCountdown > 0 || login == null || login.isEmpty) {
      return false;
    }
    return sendOtp(login);
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (isClosed) {
        timer.cancel();
        return;
      }
      final remaining = state.resendCountdown - 1;
      if (remaining <= 0) {
        timer.cancel();
        emit(state.copyWith(resendCountdown: 0));
      } else {
        emit(state.copyWith(resendCountdown: remaining));
      }
    });
  }

  Future<bool> verifyOtp({
    required String otp,
    required String phoneNumber,
  }) async {
    final login = phoneNumber.trim();
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      final result = await repo.verifyOtp(login: login, otp: otp.trim());
      return _handleAuthVerificationResult(result, login: login);
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(error, 'Could not verify the code.'),
        ),
      );
      return false;
    }
  }

  Future<bool> loginWithPassword({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      final result = await repo.loginWithPassword(
        email: cleanEmail,
        password: password,
      );
      return _handleAuthVerificationResult(result, login: cleanEmail);
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(error, 'Invalid email or password.'),
        ),
      );
      return false;
    }
  }

  Future<bool> sendSignupOtp(
    String phone, {
    String? email,
    String? name,
    String? tempToken,
  }) async {
    final normalized = phone.trim();
    final effectiveTempToken = tempToken ?? state.tempToken;
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      await repo.sendSignupOtp(
        normalized,
        email: email,
        name: name,
        tempToken: effectiveTempToken,
      );

      _startCountdownTimer();
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          isOtpSent: true,
          phoneNumber: normalized,
          resendCountdown: 60,
          clearError: true,
        ),
      );
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          isOtpSent: false,
          errorMessage: _message(error, 'Could not send the signup code.'),
        ),
      );
      return false;
    }
  }

  Future<bool> registerWithPassword({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String otp,
    required String emailOtp,
  }) async {
    final cleanEmail = email.trim();
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      final result = await repo.registerWithPassword(
        name: name.trim(),
        email: cleanEmail,
        password: password,
        phone: phone.trim(),
        otp: otp.trim(),
        emailOtp: emailOtp.trim(),
      );
      return _handleAuthVerificationResult(result, login: cleanEmail);
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(error, 'Registration could not be completed.'),
        ),
      );
      return false;
    }
  }

  static const String _googleServerClientId =
      '141443100024-ootcl7edmtcuk9qtbd8e9m3mtulqd75s.apps.googleusercontent.com';
  static const MethodChannel _googleAuthChannel = MethodChannel(
    'com.drhair.app/google_auth',
  );
  static Future<void>? _googleSignInInitFuture;

  static Future<void> _ensureGoogleSignInInitialized() async {
    final future = _googleSignInInitFuture ??= GoogleSignIn.instance.initialize(
      // This is the project's web OAuth client ID. It makes Google return
      // an ID token whose audience the API can validate.
      serverClientId: _googleServerClientId,
    );
    try {
      await future;
    } catch (_) {
      _googleSignInInitFuture = null;
      rethrow;
    }
  }

  Future<bool> loginWithGoogle() async {
    _logGoogleSignIn('started');
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      await _ensureGoogleSignInInitialized();
      const scopes = <String>[
        'email',
        'profile',
        'https://www.googleapis.com/auth/user.birthday.read',
        'https://www.googleapis.com/auth/user.gender.read',
      ];
      // Sign out prior to prompt so Android/iOS presents the account chooser
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}

      String? idToken;
      String accountEmail = '';
      String? displayName;
      GoogleSignInAccount? account;

      // On Android, invoke Credential Manager directly with
      // filterByAuthorizedAccounts = false so ALL device Gmail accounts appear
      // in the modern bottom sheet picker instead of only previously used ones.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          final result = await _googleAuthChannel
              .invokeMapMethod<String, dynamic>(
                'signInWithBottomSheet',
                <String, dynamic>{'serverClientId': _googleServerClientId},
              );
          if (result != null) {
            idToken = result['idToken']?.toString();
            accountEmail = result['email']?.toString() ?? '';
            displayName = result['displayName']?.toString();
          }
        } on PlatformException catch (error) {
          if (error.code == 'CANCELED') {
            _logGoogleSignIn('account selection canceled');
            emit(state.copyWith(status: AuthStatus.unauthenticated));
            return false;
          }
          // Fall back to standard GoogleSignIn.instance.authenticate() if the
          // bottom sheet UI is unavailable or in Play Services cooldown.
          if (error.code != 'UI_UNAVAILABLE') {
            rethrow;
          }
          _logGoogleSignIn('credential picker unavailable; using fallback');
        }
      }

      if (idToken == null || idToken.isEmpty) {
        try {
          account = await GoogleSignIn.instance.authenticate(scopeHint: scopes);
        } on GoogleSignInException catch (error) {
          if (error.code == GoogleSignInExceptionCode.canceled) {
            _logGoogleSignIn('account selection canceled');
            emit(state.copyWith(status: AuthStatus.unauthenticated));
            return false;
          }
          rethrow;
        }
        idToken = account.authentication.idToken;
        accountEmail = account.email;
        displayName = account.displayName;
      }

      if (idToken == null || idToken.isEmpty) {
        throw const AuthRepositoryException(
          'Google did not return an ID token. Check the Android app signing fingerprints in Firebase.',
        );
      }
      _logGoogleSignIn('Google returned an ID token');

      int? googleAge;
      String? googleGender;
      try {
        final authClient =
            account?.authorizationClient ??
            GoogleSignIn.instance.authorizationClient;
        final authHeaders = await authClient.authorizationHeaders(scopes);
        if (authHeaders != null) {
          final dio = Dio();
          final peopleRes = await dio.get<Map<String, dynamic>>(
            'https://people.googleapis.com/v1/people/me?personFields=birthdays,genders',
            options: Options(
              headers: authHeaders,
              sendTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 4),
            ),
          );
          final data = peopleRes.data;
          if (data != null) {
            final birthdays = data['birthdays'] as List?;
            if (birthdays != null && birthdays.isNotEmpty) {
              for (final b in birthdays) {
                if (b is Map) {
                  final date = b['date'] as Map?;
                  if (date != null && date['year'] is num) {
                    final year = (date['year'] as num).toInt();
                    final month = (date['month'] as num?)?.toInt() ?? 1;
                    final day = (date['day'] as num?)?.toInt() ?? 1;
                    final birthDate = DateTime(year, month, day);
                    final now = DateTime.now();
                    var age = now.year - birthDate.year;
                    if (now.month < birthDate.month ||
                        (now.month == birthDate.month &&
                            now.day < birthDate.day)) {
                      age--;
                    }
                    if (age >= 1 && age <= 120) {
                      googleAge = age;
                      break;
                    }
                  }
                }
              }
            }
            final genders = data['genders'] as List?;
            if (genders != null && genders.isNotEmpty) {
              final firstG = genders.first;
              if (firstG is Map) {
                final val = (firstG['value'] ?? firstG['formattedValue'])
                    ?.toString()
                    .toLowerCase();
                if (val != null) {
                  if (val.contains('female')) {
                    googleGender = 'Female';
                  } else if (val.contains('male')) {
                    googleGender = 'Male';
                  } else if (val.contains('non') || val.contains('binary')) {
                    googleGender = 'Non-binary';
                  } else {
                    googleGender = 'Prefer not to say';
                  }
                }
              }
            }
          }
        }
      } catch (_) {
        // People API is best-effort: privacy restrictions must not block login
      }

      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      _logGoogleSignIn('sending ID token to auth API');
      final result = await repo.socialLogin(
        provider: 'google',
        idToken: idToken,
        email: accountEmail,
        name: displayName,
        age: googleAge,
        gender: googleGender,
      );
      _logGoogleSignIn(
        'auth API responded: phone_verification=${result.requiresPhoneVerification}, registered=${result.isRegistered}, session=${result.token.isNotEmpty}',
      );

      final success = _handleAuthVerificationResult(
        result,
        login: accountEmail,
        socialProvider: 'google',
        socialEmail: accountEmail,
        socialName: displayName,
      );

      if (success &&
          (googleAge != null || googleGender != null) &&
          state.user != null) {
        final currentUser = state.user!;
        if (currentUser.age == null && googleAge != null) {
          await updateProfile(
            age: googleAge,
            gender: currentUser.gender ?? googleGender,
          );
        }
      }

      return success;
    } catch (error) {
      _logGoogleSignIn(_safeGoogleSignInError(error));
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(
            error,
            'Google sign-in could not be completed.',
          ),
        ),
      );
      return false;
    }
  }

  void _logGoogleSignIn(String message) {
    if (kDebugMode) debugPrint('[GoogleSignIn] $message');
  }

  String _safeGoogleSignInError(Object error) {
    if (error is AuthRepositoryException) {
      return 'failed: api_status=${error.statusCode ?? 'unknown'}, api_code=${error.errorCode ?? 'unknown'}';
    }
    if (error is PlatformException) {
      return 'failed: platform_code=${error.code}';
    }
    if (error is GoogleSignInException) {
      return 'failed: google_code=${error.code}';
    }
    if (error is DioException) {
      return 'failed: network_type=${error.type.name}, api_status=${error.response?.statusCode ?? 'unknown'}';
    }
    return 'failed: type=${error.runtimeType}';
  }

  Future<bool> loginWithApple() async {
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final isAvailable = await SignInWithApple.isAvailable();
      if (!isAvailable) {
        throw const AuthRepositoryException(
          'Apple Sign-In is not available on this device.',
        );
      }
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );
      final idToken =
          credential.identityToken ?? credential.userIdentifier ?? '';
      final email = credential.email;
      final name = [
        credential.givenName,
        credential.familyName,
      ].where((n) => n != null && n.isNotEmpty).join(' ');

      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      final result = await repo.socialLogin(
        provider: 'apple',
        idToken: idToken,
        email: email?.isNotEmpty == true ? email : null,
        name: name.isNotEmpty ? name : null,
      );

      return _handleAuthVerificationResult(
        result,
        login: email ?? 'apple-user',
        socialProvider: 'apple',
        socialEmail: email,
        socialName: name,
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(
            error,
            'Apple sign-in could not be completed.',
          ),
        ),
      );
      return false;
    }
  }

  Future<bool> verifySocialSignup({
    required String phone,
    required String otp,
  }) async {
    final tempToken = state.tempToken;
    if (tempToken == null || tempToken.isEmpty) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: 'Social session expired. Please sign in again.',
        ),
      );
      return false;
    }
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      final result = await repo.verifySocialSignup(
        phone: phone.trim(),
        otp: otp.trim(),
        tempToken: tempToken,
      );
      final authenticated = _handleAuthVerificationResult(
        result,
        login: phone.trim(),
      );
      if (authenticated && !isClosed) {
        emit(state.copyWith(isNewSocialSignup: true));
      }
      return authenticated;
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(error, 'Could not verify the code.'),
        ),
      );
      return false;
    }
  }

  void clearSocialPhoneVerification() {
    emit(state.copyWith(clearPhoneVerification: true));
  }

  Future<bool> forgotPassword(String login) async {
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      await repo.forgotPassword(login.trim());
      emit(
        state.copyWith(status: AuthStatus.unauthenticated, clearError: true),
      );
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(error, 'Could not send reset code.'),
        ),
      );
      return false;
    }
  }

  Future<bool> resetPassword({
    required String login,
    required String otp,
    required String newPassword,
  }) async {
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }
      await repo.resetPassword(
        login: login.trim(),
        otp: otp.trim(),
        newPassword: newPassword,
      );
      emit(
        state.copyWith(status: AuthStatus.unauthenticated, clearError: true),
      );
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.failure,
          errorMessage: _message(error, 'Could not reset password.'),
        ),
      );
      return false;
    }
  }

  Future<bool> completeProfile({
    required String name,
    required String verifiedLogin,
    int? age,
    String? gender,
    String? city,
    String? occupation,
  }) async {
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      }

      final user = await repo.completeProfile(
        verifiedLogin: verifiedLogin,
        name: name.trim(),
        age: age,
        gender: gender,
        city: city,
        occupation: occupation,
      );
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
          isRegistered: true,
          hasCompletedAssessment: false,
          nextStep: 'ASSESSMENT',
          isOtpSent: false,
          clearError: true,
        ),
      );
      if (state.sessionToken?.isNotEmpty == true) {
        unawaited(
          FirebasePushService.syncDeviceTokenWithBackend(
            accessToken: state.sessionToken,
          ).then<void>((_) {}),
        );
      }
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.profileRequired,
          errorMessage: _message(error, 'Could not save your profile.'),
        ),
      );
      return false;
    }
  }

  Future<void> syncDetectedCity(String detectedCity) async {
    final cleanCity = detectedCity.trim();
    final current = state.user;
    if (current == null ||
        state.status != AuthStatus.authenticated ||
        state.isGuest) {
      return;
    }
    final profileCity = current.city?.trim() ?? '';
    if (profileCity.isNotEmpty) {
      UserLocationService.instance.hydrateFromProfile(city: profileCity);
      return;
    }
    if (cleanCity.isEmpty || repository == null) return;
    try {
      final updated = await repository!.updateProfile(city: cleanCity);
      if (!isClosed) {
        emit(state.copyWith(user: updated));
      }
    } catch (_) {
      // Best-effort silent profile sync; never surface background location errors.
    }
  }

  Future<bool> updateProfile({
    String? name,
    String? email,
    String? phone,
    int? age,
    bool clearAge = false,
    String? gender,
    String? city,
    String? occupation,
    Uint8List? photoBytes,
    String? photoFilename,
    String? photoUrl,
    bool clearPhoto = false,
  }) async {
    final current = state.user;
    if (current == null) return false;
    emit(state.copyWith(clearError: true));
    try {
      final repo = repository;
      UserModel updated;
      if (repo == null) {
        throw const AuthRepositoryException(
          'Authentication is not configured.',
        );
      } else {
        updated = await repo.updateProfile(
          name: name,
          age: age,
          clearAge: clearAge,
          gender: gender,
          city: city,
          occupation: occupation,
          profileUrl: photoUrl,
          clearProfileUrl: clearPhoto,
          profilePhotoBytes: !clearPhoto ? photoBytes : null,
          profilePhotoFilename: !clearPhoto ? photoFilename : null,
        );
      }
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          user: updated,
          clearError: true,
        ),
      );
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          user: current,
          errorMessage: _message(error, 'Could not update your profile.'),
        ),
      );
      return false;
    }
  }

  Future<void> refreshProfile() async {
    final repo = repository;
    if (repo == null) return;
    try {
      final restored = await repo.restoreSession();
      if (restored?.user != null) {
        emit(state.copyWith(user: restored!.user, clearError: true));
      }
    } catch (error) {
      emit(
        state.copyWith(
          errorMessage: _message(error, 'Could not refresh your profile.'),
        ),
      );
    }
  }

  void resetToPhoneStep() {
    _countdownTimer?.cancel();
    emit(
      state.copyWith(
        status: AuthStatus.unauthenticated,
        isOtpSent: false,
        resendCountdown: 0,
        phoneNumber: '',
        clearError: true,
      ),
    );
  }

  Future<void> signOut() async {
    _countdownTimer?.cancel();
    final currentToken = state.sessionToken;
    PatientClinicalApi.clearMemoryCache();
    UserLocationService.instance.clearSessionCache();
    emit(const AuthState(status: AuthStatus.unauthenticated));
    if (currentToken != null && currentToken.isNotEmpty) {
      unawaited(
        FirebasePushService.unregisterDeviceToken(accessToken: currentToken),
      );
    }
    try {
      await _ensureGoogleSignInInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    try {
      await repository?.clearSession();
    } catch (_) {
      // Local session storage must still be cleared by the repository even if
      // remote revocation is unavailable.
    }
  }

  Future<bool> deleteAccount() async {
    _countdownTimer?.cancel();
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final repo = repository;
      if (repo != null) {
        await repo.deleteAccount();
      }
      emit(const AuthState(status: AuthStatus.unauthenticated));
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          errorMessage: _message(
            error,
            'Could not delete your account. Please try again.',
          ),
        ),
      );
      return false;
    }
  }

  String _message(Object error, String fallback) {
    if (error is AuthRepositoryException && error.message.isNotEmpty) {
      return error.message;
    }
    return fallback;
  }

  @visibleForTesting
  void emitForTesting(AuthState nextState) => emit(nextState);

  @override
  Future<void> close() {
    _countdownTimer?.cancel();
    return super.close();
  }
}
