import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class PhoneOtpSendResult {
  const PhoneOtpSendResult({
    required this.phoneNumber,
    required this.attempt,
    this.verificationId,
    this.resendToken,
    this.autoVerifiedCredential,
  });

  final String phoneNumber;
  final int attempt;
  final String? verificationId;
  final int? resendToken;
  final PhoneAuthCredential? autoVerifiedCredential;

  bool get wasAutoVerified => autoVerifiedCredential != null;
}

class PhoneOtpService {
  PhoneOtpService({
    FirebaseAuth? firebaseAuth,
    Connectivity? connectivity,
  })  : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
        _connectivity = connectivity ?? Connectivity();

  static const bool _firebasePhoneAuthTestMode = bool.fromEnvironment(
    'FIREBASE_PHONE_AUTH_TEST_MODE',
    defaultValue: false,
  );

  final FirebaseAuth _firebaseAuth;
  final Connectivity _connectivity;

  Future<PhoneOtpSendResult> sendOtp({
    required String phoneNumber,
    int? forceResendingToken,
    Duration timeout = const Duration(seconds: 60),
    int maxAttempts = 2,
  }) async {
    final normalizedPhone = normalizePhoneNumber(phoneNumber);
    final attempts = maxAttempts < 1 ? 1 : maxAttempts;

    await _configurePhoneAuthSettings();

    for (var attempt = 1; attempt <= attempts; attempt += 1) {
      await _ensureNetworkAvailable();
      _log(
        'sendOtp attempt=$attempt/$attempts phone=${_maskedPhone(normalizedPhone)} '
        'forceResend=${forceResendingToken != null} timeout=${timeout.inSeconds}s',
      );

      try {
        return await _sendOtpAttempt(
          phoneNumber: normalizedPhone,
          forceResendingToken: forceResendingToken,
          timeout: timeout,
          attempt: attempt,
        );
      } on FirebaseAuthException catch (error, stackTrace) {
        logFirebaseAuthException('sendOtp attempt=$attempt', error, stackTrace);
        if (attempt >= attempts || !_isRetryable(error)) {
          rethrow;
        }
        await Future<void>.delayed(_retryDelay(attempt));
      }
    }

    throw FirebaseAuthException(
      code: 'internal-error',
      message: 'Unable to start phone verification. Please try again.',
    );
  }

  Future<PhoneOtpSendResult> _sendOtpAttempt({
    required String phoneNumber,
    required Duration timeout,
    required int attempt,
    int? forceResendingToken,
  }) async {
    final completer = Completer<PhoneOtpSendResult>();

    await _firebaseAuth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      forceResendingToken: forceResendingToken,
      timeout: timeout,
      verificationCompleted: (credential) {
        _log(
          'verificationCompleted phone=${_maskedPhone(phoneNumber)} '
          'provider=${credential.providerId} signInMethod=${credential.signInMethod}',
        );
        if (!completer.isCompleted) {
          completer.complete(
            PhoneOtpSendResult(
              phoneNumber: phoneNumber,
              attempt: attempt,
              autoVerifiedCredential: credential,
            ),
          );
        }
      },
      verificationFailed: (error) {
        logFirebaseAuthException('verificationFailed', error, error.stackTrace);
        if (!completer.isCompleted) {
          completer.completeError(error, error.stackTrace);
        }
      },
      codeSent: (verificationId, resendToken) {
        _log(
          'codeSent phone=${_maskedPhone(phoneNumber)} '
          'verificationIdLength=${verificationId.length} '
          'resendTokenPresent=${resendToken != null}',
        );
        if (!completer.isCompleted) {
          completer.complete(
            PhoneOtpSendResult(
              phoneNumber: phoneNumber,
              attempt: attempt,
              verificationId: verificationId,
              resendToken: resendToken,
            ),
          );
        }
      },
      codeAutoRetrievalTimeout: (verificationId) {
        _log(
          'codeAutoRetrievalTimeout phone=${_maskedPhone(phoneNumber)} '
          'verificationIdLength=${verificationId.length}',
        );
        if (!completer.isCompleted) {
          completer.complete(
            PhoneOtpSendResult(
              phoneNumber: phoneNumber,
              attempt: attempt,
              verificationId: verificationId,
            ),
          );
        }
      },
    );

    return completer.future;
  }

  Future<void> _configurePhoneAuthSettings() async {
    if (!kDebugMode) {
      return;
    }

    await _firebaseAuth.setSettings(
      appVerificationDisabledForTesting: _firebasePhoneAuthTestMode,
      forceRecaptchaFlow: false,
    );
    _log(
      'settings debug=true appVerificationDisabledForTesting=$_firebasePhoneAuthTestMode '
      'forceRecaptchaFlow=false',
    );
  }

  Future<void> _ensureNetworkAvailable() async {
    final Object result = await _connectivity.checkConnectivity();
    final hasConnection = _hasConnection(result);

    _log('network connectivity=$result hasConnection=$hasConnection');

    if (!hasConnection) {
      throw FirebaseAuthException(
        code: 'network-request-failed',
        message:
            'No internet connection. Please connect and request OTP again.',
      );
    }
  }

  Duration _retryDelay(int attempt) {
    return Duration(milliseconds: 700 * attempt);
  }

  bool _isRetryable(FirebaseAuthException error) {
    const retryableCodes = <String>{
      'network-request-failed',
      'internal-error',
      'unknown',
    };
    return retryableCodes.contains(error.code);
  }

  bool _hasConnection(Object result) {
    if (result is ConnectivityResult) {
      return result != ConnectivityResult.none;
    }
    if (result is Iterable<ConnectivityResult>) {
      return result.any(
        (connectivityResult) => connectivityResult != ConnectivityResult.none,
      );
    }
    return false;
  }

  static String normalizePhoneNumber(String value) {
    final trimmed = value.trim().replaceAll(' ', '');
    if (trimmed.isEmpty) {
      throw Exception('Phone number is required.');
    }
    if (!trimmed.startsWith('+')) {
      throw Exception('Use phone number with country code (example: +91...).');
    }
    if (!RegExp(r'^\+\d{8,15}$').hasMatch(trimmed)) {
      throw Exception('Enter a valid phone number with country code.');
    }
    return trimmed;
  }

  static void logFirebaseAuthException(
    String context,
    FirebaseAuthException error, [
    StackTrace? stackTrace,
  ]) {
    _log(
      '$context FirebaseAuthException '
      'code=${error.code} message=${error.message} '
      'email=${error.email ?? '-'} phone=${_maskedPhone(error.phoneNumber)} '
      'credential=${error.credential?.providerId ?? '-'}',
    );
    if (stackTrace != null) {
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  static String _maskedPhone(String? phoneNumber) {
    final value = phoneNumber ?? '';
    if (value.length <= 4) {
      return value.isEmpty ? '-' : '****';
    }
    final prefix = List<String>.filled(value.length - 4, '*').join();
    return '$prefix${value.substring(value.length - 4)}';
  }

  static void _log(String message) {
    debugPrint('PhoneAuth: $message');
  }
}
