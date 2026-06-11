import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';

abstract class IAuthRepository {
  UserModel? get currentUser;
  bool get isEmailVerified;
  bool get requiresEmailVerification;

  Future<UserModel> signIn({required String email, required String password});

  Future<UserModel> signUp({required String email, required String password});

  Future<UserModel> signInWithGoogle();

  Future<UserModel> signInWithApple();

  Future<void> sendPhoneOtp({required String phoneNumber});

  Future<UserModel> verifyPhoneOtp({required String otpCode});

  Future<void> sendEmailVerification();

  Future<bool> reloadAndCheckEmailVerified();

  Future<void> sendSignInLinkToEmail({
    required String email,
    required ActionCodeSettings actionCodeSettings,
  });

  Future<UserModel> signInWithEmailLink({
    required String email,
    required String emailLink,
  });

  Future<void> sendMagicLink({required String email});

  Future<void> signOut();

  Future<void> updateCurrentUser(UserModel user);
}

class InMemoryAuthRepository implements IAuthRepository {
  InMemoryAuthRepository(this._authService);

  final AuthService _authService;

  @override
  UserModel? get currentUser => _authService.currentUser;

  @override
  bool get isEmailVerified => true;

  @override
  bool get requiresEmailVerification => false;

  @override
  Future<UserModel> signIn({required String email, required String password}) {
    return _authService.signIn(email: email, password: password);
  }

  @override
  Future<UserModel> signUp({required String email, required String password}) {
    return _authService.signUp(email: email, password: password);
  }

  @override
  Future<UserModel> signInWithGoogle() {
    throw Exception('Google login is available only when Firebase is enabled.');
  }

  @override
  Future<UserModel> signInWithApple() async {
    throw Exception('Apple login is available only when Firebase is enabled.');
  }

  @override
  Future<void> sendPhoneOtp({required String phoneNumber}) async {
    throw Exception('OTP login is available only when Firebase is enabled.');
  }

  @override
  Future<UserModel> verifyPhoneOtp({required String otpCode}) async {
    throw Exception('OTP login is available only when Firebase is enabled.');
  }

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<bool> reloadAndCheckEmailVerified() async {
    return true;
  }

  @override
  Future<void> sendSignInLinkToEmail({
    required String email,
    required ActionCodeSettings actionCodeSettings,
  }) async {
    throw Exception(
      'Passwordless email link login is available only when Firebase is enabled.',
    );
  }

  @override
  Future<UserModel> signInWithEmailLink({
    required String email,
    required String emailLink,
  }) async {
    throw Exception(
      'Passwordless email link login is available only when Firebase is enabled.',
    );
  }

  @override
  Future<void> sendMagicLink({required String email}) async {
    throw Exception(
      'Passwordless email link login is available only when Firebase is enabled.',
    );
  }

  @override
  Future<void> signOut() {
    return _authService.signOut();
  }

  @override
  Future<void> updateCurrentUser(UserModel user) {
    return _authService.updateCurrentUser(user);
  }
}

class FirebaseAuthRepository implements IAuthRepository {
  static const String _androidPackageName = 'com.sirixo.tago';
  static const String _iosBundleId = 'com.example.goCard';
  static const String _emailLinkUrl =
      'https://tago-6b7e7.firebaseapp.com/finishSignIn';
  static const bool _firebasePhoneAuthTestMode = bool.fromEnvironment(
    'FIREBASE_PHONE_AUTH_TEST_MODE',
    defaultValue: false,
  );

  FirebaseAuthRepository({
    FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  })  : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _googleSignIn = googleSignIn ?? _createGoogleSignIn();

  final FirebaseAuth _firebaseAuth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;
  String? _phoneVerificationId;
  int? _phoneResendToken;

  UserModel? _currentUserCache;

  static GoogleSignIn _createGoogleSignIn() {
    if (kIsWeb) {
      return GoogleSignIn(
        clientId:
            '703665128118-2o3egpkh0lcem8knjb98ib6pcm6d2fdg.apps.googleusercontent.com',
        scopes: const <String>['email', 'profile'],
      );
    }

    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return GoogleSignIn(
        clientId:
            '703665128118-2o3egpkh0lcem8knjb98ib6pcm6d2fdg.apps.googleusercontent.com',
        scopes: const <String>['email', 'profile'],
      );
    }

    return GoogleSignIn(
      scopes: const <String>['email', 'profile'],
    );
  }

  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  @override
  bool get isEmailVerified {
    if (!requiresEmailVerification) {
      return true;
    }
    return _firebaseAuth.currentUser?.emailVerified ?? false;
  }

  @override
  bool get requiresEmailVerification {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      return false;
    }
    final hasPasswordProvider =
        user.providerData.any((provider) => provider.providerId == 'password');
    final hasEmail = (user.email ?? '').trim().isNotEmpty;
    return hasPasswordProvider && hasEmail;
  }

  @override
  UserModel? get currentUser {
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) {
      _currentUserCache = null;
      return null;
    }
    return _currentUserCache ?? _defaultUserFor(firebaseUser);
  }

  @override
  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final normalizedEmail = _normalizeEmail(email);
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw Exception('Unable to login. Please try again.');
      }

      final user = await _readOrCreateUserOrFallback(firebaseUser);
      _currentUserCache = user;
      return user;
    } on FirebaseAuthException catch (error) {
      throw Exception(_messageForAuthError(error));
    }
  }

  @override
  Future<UserModel> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final normalizedEmail = _normalizeEmail(email);
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw Exception('Unable to create account. Please try again.');
      }

      final user =
          _defaultUserFor(firebaseUser, emailOverride: normalizedEmail);
      await _saveUserProfileOrFallback(firebaseUser, user);
      if (!firebaseUser.emailVerified) {
        await firebaseUser.sendEmailVerification();
      }
      _currentUserCache = user;
      return user;
    } on FirebaseAuthException catch (error) {
      throw Exception(_messageForAuthError(error));
    }
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    try {
      UserCredential credential;
      if (kIsWeb) {
        credential = await _firebaseAuth.signInWithPopup(GoogleAuthProvider());
      } else {
        final googleUser = await _googleSignIn.signIn();
        if (googleUser == null) {
          throw Exception('Google sign-in was cancelled.');
        }

        final googleAuth = await googleUser.authentication;
        final authCredential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        credential = await _firebaseAuth.signInWithCredential(authCredential);
      }

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw Exception('Unable to sign in with Google. Please try again.');
      }

      final user = await _readOrCreateUserOrFallback(firebaseUser);
      _currentUserCache = user;
      return user;
    } on PlatformException catch (error) {
      if (error.code == 'sign_in_canceled') {
        throw Exception('Google sign-in was cancelled.');
      }
      throw Exception(
        'Google sign-in failed. Enable Google provider and add SHA-1/SHA-256 in Firebase.',
      );
    } on FirebaseAuthException catch (error) {
      throw Exception(_messageForAuthError(error));
    }
  }

  @override
  Future<UserModel> signInWithApple() async {
    try {
      final isAvailable = await SignInWithApple.isAvailable();
      if (!isAvailable) {
        throw Exception('Apple sign-in is not available on this device.');
      }

      final rawNonce = _generateNonce();
      final nonce = _sha256OfString(rawNonce);
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: const <AppleIDAuthorizationScopes>[
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );
      final identityToken = appleCredential.identityToken;
      if (identityToken == null || identityToken.isEmpty) {
        throw Exception('Apple sign-in did not return a valid identity token.');
      }

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: identityToken,
        rawNonce: rawNonce,
      );

      final authResult =
          await _firebaseAuth.signInWithCredential(oauthCredential);
      final firebaseUser = authResult.user;
      if (firebaseUser == null) {
        throw Exception('Unable to sign in with Apple. Please try again.');
      }

      final user = await _readOrCreateUserOrFallback(
        firebaseUser,
        displayNameOverride: _appleDisplayName(appleCredential),
      );
      _currentUserCache = user;
      return user;
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        throw Exception('Apple sign-in was cancelled.');
      }
      throw Exception('Apple sign-in failed. Please try again.');
    } on FirebaseAuthException catch (error) {
      throw Exception(_messageForAuthError(error));
    }
  }

  @override
  Future<void> sendPhoneOtp({required String phoneNumber}) async {
    if (kIsWeb) {
      throw Exception(
        'Phone OTP is currently supported on Android and iOS in this app.',
      );
    }

    final normalizedPhone = _normalizePhoneNumber(phoneNumber);
    final completer = Completer<void>();
    _phoneVerificationId = null;

    await _configurePhoneAuthSettings();

    await _firebaseAuth.verifyPhoneNumber(
      phoneNumber: normalizedPhone,
      forceResendingToken: _phoneResendToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) async {
        debugPrint('PhoneAuth: verificationCompleted');
        try {
          final authResult =
              await _firebaseAuth.signInWithCredential(credential);
          final firebaseUser = authResult.user;
          if (firebaseUser != null) {
            final user = await _readOrCreateUserOrFallback(firebaseUser);
            _currentUserCache = user;
          }
          if (!completer.isCompleted) {
            completer.complete();
          }
        } catch (error) {
          if (!completer.isCompleted) {
            completer.completeError(error);
          }
        }
      },
      verificationFailed: (error) {
        debugPrint(
          'PhoneAuth: verificationFailed code=${error.code} message=${error.message}',
        );
        if (!completer.isCompleted) {
          completer.completeError(Exception(_messageForAuthError(error)));
        }
      },
      codeSent: (verificationId, resendToken) {
        debugPrint('PhoneAuth: codeSent');
        _phoneVerificationId = verificationId;
        _phoneResendToken = resendToken;
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
      codeAutoRetrievalTimeout: (verificationId) {
        debugPrint('PhoneAuth: codeAutoRetrievalTimeout');
        _phoneVerificationId ??= verificationId;
      },
    );

    await completer.future;
  }

  Future<void> _configurePhoneAuthSettings() async {
    if (!kDebugMode) {
      return;
    }

    // Keep test mode opt-in only. Real devices should use Firebase's normal
    // Play Integrity flow; reCAPTCHA is only a native SDK fallback.
    await _firebaseAuth.setSettings(
      appVerificationDisabledForTesting: _firebasePhoneAuthTestMode,
      forceRecaptchaFlow: false,
    );
  }

  @override
  Future<UserModel> verifyPhoneOtp({required String otpCode}) async {
    final verificationId = _phoneVerificationId;
    if (verificationId == null || verificationId.isEmpty) {
      throw Exception('Please request OTP first.');
    }

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otpCode.trim(),
      );
      final authResult = await _firebaseAuth.signInWithCredential(credential);
      final firebaseUser = authResult.user;
      if (firebaseUser == null) {
        throw Exception('Unable to verify OTP. Please try again.');
      }

      final user = await _readOrCreateUserOrFallback(firebaseUser);
      _currentUserCache = user;
      _phoneVerificationId = null;
      return user;
    } on FirebaseAuthException catch (error) {
      throw Exception(_messageForAuthError(error));
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw Exception('No logged-in user found.');
    }
    if (!user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  @override
  Future<bool> reloadAndCheckEmailVerified() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      return false;
    }

    await user.reload();
    return _firebaseAuth.currentUser?.emailVerified ?? false;
  }

  @override
  Future<void> sendSignInLinkToEmail({
    required String email,
    required ActionCodeSettings actionCodeSettings,
  }) async {
    final normalizedEmail = _normalizeEmail(email);
    await _firebaseAuth.sendSignInLinkToEmail(
      email: normalizedEmail,
      actionCodeSettings: actionCodeSettings,
    );
  }

  @override
  Future<UserModel> signInWithEmailLink({
    required String email,
    required String emailLink,
  }) async {
    if (!_firebaseAuth.isSignInWithEmailLink(emailLink)) {
      throw Exception('That email sign-in link is invalid or expired.');
    }

    final normalizedEmail = _normalizeEmail(email);
    final credential = await _firebaseAuth.signInWithEmailLink(
      email: normalizedEmail,
      emailLink: emailLink,
    );

    final firebaseUser = credential.user;
    if (firebaseUser == null) {
      throw Exception('Unable to sign in with email link.');
    }

    final user = await _readOrCreateUserOrFallback(firebaseUser);
    _currentUserCache = user;
    return user;
  }

  @override
  Future<void> sendMagicLink({required String email}) {
    return sendSignInLinkToEmail(
      email: email,
      actionCodeSettings: ActionCodeSettings(
        url: _emailLinkUrl,
        handleCodeInApp: true,
        androidPackageName: _androidPackageName,
        androidInstallApp: true,
        androidMinimumVersion: '23',
        iOSBundleId: _iosBundleId,
      ),
    );
  }

  @override
  Future<void> signOut() async {
    await _firebaseAuth.signOut();
    if (!kIsWeb) {
      await _googleSignIn.signOut();
    }
    _currentUserCache = null;
  }

  @override
  Future<void> updateCurrentUser(UserModel user) async {
    final firebaseUser = _firebaseAuth.currentUser;
    final userId = firebaseUser?.uid ?? user.id;
    final userToSave = user.copyWith(id: userId);

    try {
      await _usersCollection.doc(userId).set(
            userToSave.toJson(),
            SetOptions(merge: true),
          );
    } catch (error) {
      if (!_isProfileSyncFailure(error)) {
        rethrow;
      }
      debugPrint(
          'Auth profile update failed; continuing with local user: $error');
    }
    _currentUserCache = userToSave;
  }

  Future<void> _saveUserProfileOrFallback(
    User firebaseUser,
    UserModel user,
  ) async {
    try {
      await _usersCollection.doc(firebaseUser.uid).set(user.toJson());
    } catch (error) {
      if (!_isProfileSyncFailure(error)) {
        rethrow;
      }
      debugPrint(
          'Auth profile save failed; continuing with local user: $error');
    }
  }

  Future<UserModel> _readOrCreateUserOrFallback(
    User firebaseUser, {
    String? displayNameOverride,
  }) async {
    try {
      return await _readOrCreateUser(
        firebaseUser,
        displayNameOverride: displayNameOverride,
      );
    } catch (error) {
      if (!_isProfileSyncFailure(error)) {
        rethrow;
      }
      debugPrint(
          'Auth profile sync failed; continuing with local user: $error');
      return _defaultUserFor(
        firebaseUser,
        displayNameOverride: displayNameOverride,
      );
    }
  }

  Future<UserModel> _readOrCreateUser(
    User firebaseUser, {
    String? displayNameOverride,
  }) async {
    final userDocRef = _usersCollection.doc(firebaseUser.uid);
    final snapshot = await userDocRef.get();
    final data = snapshot.data();
    if (data != null) {
      try {
        final existing = UserModel.fromJson(data);
        if (existing.id == firebaseUser.uid) {
          if (displayNameOverride == null ||
              displayNameOverride.trim().isEmpty) {
            return existing;
          }

          final updated = existing.copyWith(name: displayNameOverride.trim());
          await userDocRef.set(updated.toJson(), SetOptions(merge: true));
          return updated;
        }
      } catch (_) {
        // Falls through to regenerate profile safely.
      }
    }

    final fallback = _defaultUserFor(
      firebaseUser,
      displayNameOverride: displayNameOverride,
    );
    await userDocRef.set(fallback.toJson(), SetOptions(merge: true));
    return fallback;
  }

  UserModel _defaultUserFor(
    User firebaseUser, {
    String? emailOverride,
    String? displayNameOverride,
  }) {
    final normalizedEmail =
        (emailOverride ?? firebaseUser.email ?? '').trim().toLowerCase();
    final phone = (firebaseUser.phoneNumber ?? '').trim();
    final displayName = (displayNameOverride ?? firebaseUser.displayName ?? '')
            .trim()
            .isNotEmpty
        ? (displayNameOverride ?? firebaseUser.displayName ?? '').trim()
        : normalizedEmail.isNotEmpty
            ? _nameFromEmail(normalizedEmail)
            : _nameFromPhone(phone);

    return UserModel(
      id: firebaseUser.uid,
      authEmail: normalizedEmail,
      name: displayName,
      company: '',
      role: '',
      phone: phone,
      phoneAlt: '',
      email: normalizedEmail,
      website: '',
      linkedin: '',
    );
  }

  String _nameFromEmail(String email) {
    final localPart = email.split('@').first;
    if (localPart.isEmpty) {
      return 'New User';
    }
    return '${localPart[0].toUpperCase()}${localPart.substring(1)}';
  }

  String _nameFromPhone(String phone) {
    if (phone.isEmpty) {
      return 'New User';
    }
    final digits = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.length >= 4) {
      return 'User ${digits.substring(digits.length - 4)}';
    }
    return 'Phone User';
  }

  String _messageForAuthError(FirebaseAuthException error) {
    final message = error.message ?? '';
    switch (error.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'email-already-in-use':
        return 'Account already exists for this email.';
      case 'weak-password':
        return 'Password is too weak.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your connection.';
      case 'app-not-authorized':
      case 'captcha-check-failed':
      case 'invalid-app-credential':
      case 'missing-client-identifier':
        return 'Phone verification is not configured correctly for this app. Add this Android package and SHA-1/SHA-256 in Firebase, then try OTP again.';
      case 'web-context-cancelled':
        return 'reCAPTCHA was closed before verification finished. Please keep the verification page open until it returns to the app.';
      case 'web-context-already-present':
        return 'A reCAPTCHA verification is already open. Close it or wait a moment, then try again.';
      case 'internal-error':
        if (message.contains('CONFIGURATION_NOT_FOUND') ||
            message.contains('Recaptcha Enterprise') ||
            message.contains('siteKey')) {
          return 'Phone auth is not fully configured in Firebase yet. For debug builds, add Firebase test phone numbers or keep app verification disabled for testing. For real devices, add SHA-1/SHA-256 in Firebase and enable Phone sign-in.';
        }
        return message.isEmpty
            ? 'Internal authentication error. Please try again.'
            : message;
      case 'operation-not-allowed':
        return 'This sign-in method is disabled in Firebase console.';
      case 'invalid-phone-number':
        return 'Enter a valid phone number with country code (example: +91...).';
      case 'missing-phone-number':
        return 'Phone number is required.';
      case 'invalid-verification-code':
        return 'Invalid OTP. Please check and try again.';
      case 'invalid-verification-id':
        return 'OTP session is invalid. Please request OTP again.';
      case 'session-expired':
        return 'OTP expired. Please request a new OTP.';
      case 'quota-exceeded':
        return 'SMS quota exceeded. Please try again later.';
      default:
        return message.isEmpty
            ? 'Authentication failed. Please try again.'
            : message;
    }
  }

  String _normalizeEmail(String email) {
    final normalized = email.trim().toLowerCase();
    if (!normalized.startsWith('null')) {
      return normalized;
    }

    final withoutNullPrefix = normalized.substring(4).trim();
    if (_looksLikeEmail(withoutNullPrefix)) {
      return withoutNullPrefix;
    }
    return normalized;
  }

  bool _looksLikeEmail(String value) {
    const pattern = r'^[\w\-.]+@([\w-]+\.)+[\w-]{2,}$';
    return RegExp(pattern).hasMatch(value);
  }

  String _normalizePhoneNumber(String value) {
    final trimmed = value.trim().replaceAll(' ', '');
    if (trimmed.isEmpty) {
      throw Exception('Phone number is required.');
    }
    if (!trimmed.startsWith('+')) {
      throw Exception('Use phone number with country code (example: +91...).');
    }
    return trimmed;
  }

  bool _isProfileSyncFailure(Object error) {
    if (error is FirebaseException) {
      const handledCodes = <String>{
        'permission-denied',
        'unavailable',
        'network-request-failed',
        'aborted',
        'deadline-exceeded',
      };
      if (handledCodes.contains(error.code)) {
        return true;
      }
    }

    final message = error.toString().toLowerCase();
    return message.contains('missing or insufficient permissions') ||
        message.contains('permission_denied') ||
        message.contains('permission-denied') ||
        message.contains('unable to resolve host') ||
        message.contains('unknownhostexception') ||
        message.contains('network is unreachable') ||
        message.contains('timed out') ||
        message.contains('unavailable');
  }

  String _sha256OfString(String input) {
    final bytes = utf8.encode(input);
    return sha256.convert(bytes).toString();
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List<String>.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
      growable: false,
    ).join();
  }

  String? _appleDisplayName(AuthorizationCredentialAppleID credential) {
    final givenName = credential.givenName?.trim() ?? '';
    final familyName = credential.familyName?.trim() ?? '';
    final fullName = '$givenName $familyName'.trim();
    return fullName.isEmpty ? null : fullName;
  }
}
